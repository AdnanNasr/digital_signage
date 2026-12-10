import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'widget_test.dart' as helpers;

class ShutdownServer extends helpers.FakeServer {
  final requests = <http.Request>[];
  int statusRequests = 0;
  int shutdownStatus = 200;
  bool dropConnection = false;
  Completer<http.Response>? pending;

  @override
  Future<http.Response> handle(http.Request request) async {
    if (request.url.path == '/system/shutdown') {
      requests.add(request);
      if (dropConnection) throw http.ClientException('offline');
      return pending == null
          ? http.Response('{"success":true}', shutdownStatus)
          : pending!.future;
    }
    if (request.url.path == '/api/player/status') statusRequests++;
    return super.handle(request);
  }
}

void main() {
  testWidgets(
    'cancel and dismiss never send shutdown; confirm uses authenticated POST',
    (tester) async {
      final server = ShutdownServer();
      await helpers.openApp(tester, server, width: 320);
      await helpers.login(tester);
      await helpers.tapControl(tester, 'Gerät herunterfahren');
      expect(find.text('Gerät wirklich herunterfahren?'), findsOneWidget);
      expect(server.requests, isEmpty);
      await helpers.tapControl(tester, 'Abbrechen');
      expect(server.requests, isEmpty);
      await helpers.tapControl(tester, 'Gerät herunterfahren');
      Navigator.of(tester.element(find.byType(AlertDialog))).pop();
      await tester.pumpAndSettle();
      expect(server.requests, isEmpty);
      await helpers.tapControl(tester, 'Gerät herunterfahren');
      await helpers.tapControl(tester, 'Jetzt herunterfahren');
      expect(server.requests, hasLength(1));
      expect(server.requests.single.method, 'POST');
      expect(
        server.requests.single.headers['Authorization'],
        'Bearer DemoPass123',
      );
      expect(server.requests.single.body, isEmpty);
      expect(find.text('Gerät wird heruntergefahren'), findsOneWidget);
      final polls = server.statusRequests;
      await tester.pump(const Duration(seconds: 15));
      expect(server.statusRequests, polls);
      expect(tester.takeException(), isNull);
      await helpers.closeApp(tester);
    },
  );

  testWidgets('pending shutdown disables duplicate requests', (tester) async {
    final server = ShutdownServer()..pending = Completer<http.Response>();
    await helpers.openApp(tester, server);
    await helpers.login(tester);
    await helpers.tapControl(tester, 'Gerät herunterfahren');
    await tester.tap(find.text('Jetzt herunterfahren'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Gerät herunterfahren'),
          )
          .onPressed,
      isNull,
    );
    expect(server.requests, hasLength(1));
    server.pending!.complete(http.Response('{"success":true}', 200));
    await tester.pumpAndSettle();
    expect(find.text('Gerät wird heruntergefahren'), findsOneWidget);
    await helpers.closeApp(tester);
  });

  for (final status in [500, 401, 0]) {
    testWidgets('shutdown failure $status does not report success', (
      tester,
    ) async {
      final server = ShutdownServer()
        ..shutdownStatus = status
        ..dropConnection = status == 0;
      await helpers.openApp(tester, server);
      await helpers.login(tester);
      await helpers.tapControl(tester, 'Gerät herunterfahren');
      await helpers.tapControl(tester, 'Jetzt herunterfahren');
      expect(find.text('Gerät wird heruntergefahren'), findsNothing);
      expect(
        find.textContaining(
          status == 401
              ? 'Passwort ist ungültig'
              : status == 0
              ? 'nicht bestätigt'
              : 'nicht heruntergefahren',
        ),
        findsOneWidget,
      );
      expect(server.requests, hasLength(1));
      await helpers.closeApp(tester);
    });
  }
}
