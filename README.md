# Raspberry Pi Digital Signage

A local, German-language dashboard for managing a shop display using Flutter Web, FastAPI, and MPV.
Supports images, videos, and saved playlists, without a database or cloud services during use.

## Current Features

- **Übersicht:** Connection and player status, the current file and playlist, media file counts, and playback controls.
- **Medien:** Upload images and videos, view image thumbnails and file sizes, and delete files after confirmation.
- **Wiedergabelisten / Listen:** Create and name playlists, reorder and remove items, set image duration and looping, and select and play a playlist.
- **Einstellungen:** Screen orientation and content fitting, with a preview before applying, persistent storage, and restoration when the session is ready.
- A responsive interface with the shop's logo and blue and gold colors, using Riverpod and Material 3.
- A single MPV process, status updates every five seconds, and continued playback after closing the browser.
- When playback stops, the MPV window stays black. Stopping the Python server itself terminates the player process it owns.

## Running the Server

Requires Python **3.11 or later**, MPV, and FFmpeg. Run from the project root as the regular display user:

```bash
sudo apt update
sudo apt install git gh python3-venv mpv ffmpeg
```

For the initial clone from the private repository:

```bash
cd ~
gh auth login
gh repo clone AdnanNasr/digital_signage
cd digital_signage
git switch enhancment
python3 -m venv backend/.venv
backend/.venv/bin/python -m pip install -r backend/requirements.txt
backend/.venv/bin/python backend/run.py
```

Open a terminal from the desktop session connected to the screen so MPV can access the display.
Do not run the server as root or run the old `python_project/main.py` alongside it.
Do not use multiple workers or `--reload` when running the display.

When `SIGNAGE_API_TOKEN` is not set, the server generates a password in `backend/runtime/api-token`
with permissions `600` and reuses it on subsequent starts. To read the local password:

```bash
cat backend/runtime/api-token
```

You can change it by editing the file and restarting the server. If `SIGNAGE_API_TOKEN` is set,
it takes precedence over the file; the password must contain at least 8 characters.
The password stays only in browser session memory and is not included in the frontend build or Git.

The equivalent command for `backend/run.py`, from the project root:

```bash
backend/.venv/bin/python -m uvicorn backend.app.main:app --host 127.0.0.1 --port 8000 --workers 1
```

In your IDE, select `backend/run.py` and `backend/.venv/bin/python`, or set the Uvicorn application to
`backend.app.main:app` with the project root as the working directory. You can pass `--port 8001` to the launch script.

## Running Flutter on macOS

Run the server in one terminal, then run the following from the project root in a second terminal:

```bash
flutter pub get
flutter run -d chrome --web-hostname 127.0.0.1 --web-port 8080 \
  --dart-define=API_BASE_URL=http://127.0.0.1:8000 --no-web-resources-cdn
```

The frontend is at `http://127.0.0.1:8080`, and the server address on the login screen is `http://127.0.0.1:8000`.
With Nginx, the frontend and API share an address, such as `http://192.168.178.157:8080`.
When `API_BASE_URL` is not specified, the login screen suggests the frontend's hosting address for the API.

## Images and Media

Supported formats: **JPG, JPEG, PNG, WebP, MP4, MKV, MOV, WebM**.

Select **Medien → Datei hochladen**. One file is uploaded at a time with a progress bar, followed by
`Datei wird geprüft …` until validation finishes. Uploads continue when resizing the window or navigating between pages,
and are canceled when logging out or closing the page.

FFprobe checks the video container and the presence of a video track. Pillow validates image integrity and format
and decodes images before accepting them. Non-animated images up to **16 million pixels** are supported; fake,
truncated, or extension-mismatched images are rejected. Thumbnails fit within 320×180 and preserve aspect ratio.
The default upload limit is **512 MiB** per file and is enforced during transfer, even without `Content-Length`.
Files become available to the player only after upload and validation finish; existing filenames are not overwritten automatically.

For compatibility with the previous version, images and videos remain in the same `python_project/videos` directory.
The original player code in `python_project/main.py` has not been modified.

To delete a file that is in use, remove it from all saved playlists and save them, then stop playback if it is still in
the playlist loaded in MPV. Deletion requires a confirmation dialog; editing a playlist does not delete media files.

## Playlists and Playback Selection

1. Open **Wiedergabelisten** on a computer or **Listen** on a phone.
2. Select **Neue Liste**, enter a name, and add images and videos from the **Datei hinzufügen** menu.
3. Reorder items using the up and down arrows, or remove a file from the playlist with the × button.
4. Set **Bilddauer in Sekunden** to between 1 and 3600 seconds; this duration applies only to images in this playlist.
5. Enable **Automatisch wiederholen** for looping, then click **Speichern**.
6. Click **Jetzt wiedergeben** next to the desired playlist to switch to it immediately, using the same MPV process.

The **Beim Start verwenden** option saves the playlist for the start button to use later, without interrupting
current playback. **Alle Medien** restores the default selection: all media in alphabetical order, with a
10-second image duration and looping enabled. When a playlist is already playing, use **Jetzt wiedergeben** to switch directly;
the start button in Übersicht resumes existing playback if the player is already running.

Videos play to the end. A playlist without looping ends on a black background. Empty playlists can be saved
for later editing, but cannot be played. Editing saved playlists does not reload them in MPV until they are
started again, so changes do not interrupt current playback.

Order, duration, looping, and selection are saved in `backend/runtime/playlists.json` using a temporary file
and an atomic replacement. Data persists across server and device restarts. This does not enable automatic
playback after boot; see the screen settings restoration section for starting the server automatically within the display session.
Conflicting playlist edits from two devices return a message requesting a reload instead of overwriting the other device's changes.
If the saved JSON is corrupt, the server refuses to overwrite it so recovery remains possible.

## Updating the Existing Pi Installation

Stop the Python server with `Ctrl+C`, then update the code from the actual project directory:

```bash
cd /home/admin/werbungen/digital_signage
git fetch origin
git switch enhancment
git pull --ff-only
backend/.venv/bin/python -m pip install -r backend/requirements.txt
```

Installing dependencies is required for this update because **Pillow** was added. Do not copy the `.venv` environment from macOS;
use the Pi's own environment. Do not delete `backend/runtime` during updates, as it contains the password and playlists.

Build the frontend on macOS from the project root and transfer its files:

```bash
flutter pub get
flutter build web --release --no-web-resources-cdn
rsync -av --progress build/web/ admin@192.168.178.157:signage-web/
```

On the Pi, with the existing Nginx configuration:

```bash
sudo mkdir -p /var/www/digital-signage
sudo cp -R /home/admin/signage-web/. /var/www/digital-signage/
sudo chmod -R a+rX /var/www/digital-signage
```

The paths and address above match the current project setup; adjust them if the device's username or address differs.
`~` refers to the current user, so `/home/admin` is used explicitly to avoid copying from `/root`.
Nginx needs no changes for this update if it already proxies `/api/` to `127.0.0.1:8000` as previously configured.
Restart the server from the display session:

```bash
cd /home/admin/werbungen/digital_signage
backend/.venv/bin/python backend/run.py
```

Open `http://192.168.178.157:8080` and perform a full browser reload. Test images, image duration, mixed playlists,
and playlist switching on the physical display before accepting the update.
Local tests use real MPV with the `null` video output; they do not verify visual performance on the Pi.

## Configuration and Storage

| Variable | Default | Purpose |
|---|---|---|
| `SIGNAGE_API_TOKEN` | Automatically generated local file | Optional custom password |
| `SIGNAGE_VIDEOS_DIR` | `python_project/videos` | Image and video directory |
| `SIGNAGE_RUNTIME_DIR` | `backend/runtime` | Password, lock, IPC socket, and thumbnails |
| `SIGNAGE_PLAYLISTS_FILE` | `backend/runtime/playlists.json` | Persistent playlist file |
| `SIGNAGE_MPV_BINARY` | `mpv` | Player executable |
| `SIGNAGE_FFPROBE_BINARY` | `ffprobe` | Video validation |
| `SIGNAGE_MAX_UPLOAD_MB` | `512` | Maximum size per file in MiB |
| `SIGNAGE_ALLOWED_ORIGINS` | `http://localhost:8080,http://127.0.0.1:8080` | Comma-separated allowed development frontend origins |

If you change the Flutter port, update `SIGNAGE_ALLOWED_ORIGINS` and restart the server. When hosting the frontend
and API at the same address through Nginx, you do not need to add a new origin.
Back up the media directory, playlist file, and password. Thumbnails in `runtime/previews` can be regenerated.
A short path for `SIGNAGE_RUNTIME_DIR` is preferable because of Unix socket path limits.

## REST API

### Remote Shutdown

In **Übersicht**, select **Gerät herunterfahren**. The German warning explains
that playback and the connection will stop and the device must be switched on
again locally. **Abbrechen** cancels without sending a request;
**Jetzt herunterfahren** sends an authenticated `POST /system/shutdown` without
a request body. After the server confirms success, the dashboard stops polling
and displays a shutdown notice. A lost connection alone is not treated as success.

This endpoint is outside `/api/`. If Nginx currently forwards only `/api/` to
FastAPI, add an exact location inside the existing server block:

```nginx
location = /system/shutdown {
    proxy_pass http://127.0.0.1:8000;
}
```

The backend's existing shutdown command requires the display user to have
permission to run `sudo -n /usr/bin/systemctl --no-block poweroff`.
Frontend tests mock this request and do not shut down a real device.

All requests except `/api/health` require `Authorization: Bearer <password>`.

| Method | Path | Function |
|---|---|---|
| GET | `/api/health` | Server health |
| GET | `/api/player/status` | Status, current file and playlist, and image and video counts |
| POST | `/api/player/start`, `/pause`, `/resume`, `/stop`, `/next`, `/previous`, `/restart` | Player commands; each path is under `/api/player` |
| GET | `/api/media` | Media library with `type: image/video` |
| POST | `/api/media/upload?filename=Bild.png` | Raw file bytes, without multipart encoding |
| GET | `/api/media/{id}` | File information |
| GET | `/api/media/{id}/preview` | Authentication-protected PNG image thumbnail |
| DELETE | `/api/media/{id}?confirm=true` | Delete an unused file |
| GET | `/api/playlists` | Playlists and saved selection |
| POST | `/api/playlists` | Create a playlist |
| PUT | `/api/playlists/{id}` | Update a playlist with the current `revision` |
| PUT | `/api/playlists/selected` | Default selection: `{"id":"..."}` or `{"id":null}` for all media |
| POST | `/api/playlists/{id}/start` | Select a playlist and start it immediately |
| DELETE | `/api/playlists/{id}?confirm=true` | Delete a playlist without its files, after stopping its playback if active |

Request body for creating or updating a playlist:

```json
{"name":"Schaufenster","items":["Bild.png","Werbung.mp4"],"image_duration":10,"loop":true,"revision":0}
```

The initial `revision` is 0 when creating a playlist; send the number returned by the server when updating it.
Error messages are in German: `400` for an unsafe name or missing deletion confirmation, `401` for authentication,
`404` for a missing file or playlist, `409` for a conflict, a file in use, or an empty playlist, `413` for exceeding the upload limit,
`415` for an unsupported format, `422` for invalid data, images, or videos, `503` when the player or validation tool cannot be accessed,
and `507` for full storage.

## Tests

```bash
backend/.venv/bin/python -m pip install -r backend/requirements-dev.txt
backend/.venv/bin/python -m unittest discover -s backend/tests -v
flutter analyze
flutter test
```

Integration tests require MPV and FFmpeg; otherwise, they are skipped. They use temporary files and terminate
processes after testing. Backend tests cover supported formats, fake, damaged, oversized, and animated images,
upload limits, atomic saves, reference protection and conflicts, mixed playback, looping, and playlist switching.
Flutter tests cover uploads and transfer progress, deletion, an image-only library, playlist creation, reordering,
selection and playback, narrow screens, enlarged text, and resizing the window during uploads.

## References

- [MPV JSON IPC, image duration, and looping options](https://mpv.io/manual/stable/)
- [Pillow Image and image validation](https://pillow.readthedocs.io/en/stable/reference/Image.html)
- [FastAPI CORS](https://fastapi.tiangolo.com/tutorial/cors/)
- [Starlette streaming requests](https://starlette.dev/requests/)
- [XMLHttpRequest upload progress](https://developer.mozilla.org/en-US/docs/Web/API/XMLHttpRequest/upload)

## Screen Orientation and Content Fitting

Open **Einstellungen → Bildschirmeinstellungen**. The page shows active outputs discovered by the server,
along with their actual orientation and resolution. When multiple screens are connected, select the output first;
the system does not assume an HDMI name or select another screen when the saved output is disconnected.

- **Querformat / Hochformat:** Orientations of 0, 90, 180, and 270 degrees, with a preview before applying.
- **Einpassen:** Show all content while preserving aspect ratio, with black borders when needed; the default.
- **Bildschirm ausfüllen:** Preserve aspect ratio and fill the screen by cropping excess content.
- **Strecken:** Fill the screen, potentially distorting the aspect ratio.
- **Einstellungen übernehmen:** Apply orientation and fitting together and save them after success.
- **Auf Standard zurücksetzen:** Reset the selected output to 0 degrees and Einpassen after confirmation.

The preview is schematic and uses a 16:9 example; it is not a screenshot of the connected display. Rotation is
handled by the display system; the server does not add another rotation in MPV. Fitting uses MPV's
`keepaspect` and `panscan` properties through the existing IPC connection and is saved even if the player has not started yet.
Changing settings does not restart MPV or cancel a paused state. The display system may briefly interrupt output
when rotating it, depending on the display driver.

### Raspberry Pi Requirements

Run the server as the desktop user from the display session, without root or sudo:

```bash
sudo apt update
sudo apt install wlr-randr x11-xserver-utils
```

The server selects `wlr-randr` when a Wayland session is available, or `xrandr --query` for an X11 session.
It does not use Xwayland as a fallback for rotating a Wayland display. The Wayland compositor must support
the `wlr-output-management` protocol, as compatible Pi environments do. Having the tool installed is not enough.
The server respects explicitly set `WAYLAND_DISPLAY` and `DISPLAY` values. When started over SSH without
desktop environment variables, it discovers the same user's live Wayland socket in `XDG_RUNTIME_DIR`,
or `/run/user/<uid>` if the variable is missing. It verifies directory and socket ownership and rejects symbolic
links and stale sockets. It passes the discovered environment to `wlr-randr` and MPV without globally changing the server's environment.
It does not search other users' sessions or automatically discover a desktop session when running as root.
If multiple live sockets are found, it requests an explicit `WAYLAND_DISPLAY` instead of choosing a random session.
On macOS or a server without a graphical session, screen rotation is reported as unavailable, while MPV fitting remains adjustable.

Settings are saved in `backend/runtime/display.json`, with atomic file replacement after verifying that
application succeeded. If saving or applying fails, the system attempts to restore the previous orientation and fitting,
and reports an explicit error if restoration also fails. The saved configuration is not deleted when the screen is disconnected.

When the server starts, content fitting is restored immediately. If an output is saved, a background worker
checks it every five seconds and restores its orientation once the session is ready or the output is reconnected, without starting another MPV process.
This worker also restores the saved orientation if it is changed externally; use the dashboard to change the persistent setting.
Include `display.json` in backups alongside playlists and the password.

### Restoration After Device Boot

Restoration requires the server to start automatically **inside the user's graphical session**. Running it as a root
service or before desktop login does not provide the required environment. If the server already starts with the session,
do not add another instance. On a Pi using labwc, you can add the following line to
`/home/admin/.config/labwc/autostart`, preserving existing lines:

```sh
/home/admin/werbungen/digital_signage/backend/.venv/bin/python /home/admin/werbungen/digital_signage/backend/run.py >> /home/admin/signage-backend.log 2>&1 &
```

Create the `.config/labwc` directory and `autostart` file as `admin` if they do not exist.
This example is specific to labwc; on X11, use the desktop environment's own autostart mechanism.
Do not add competing rotation settings to display session files. Automatic graphical login is required if
the device must operate unattended after boot. Restoring settings does not automatically start a playlist.

### Display API

Endpoints are protected by the same password:

| Method | Path | Request / Function |
|---|---|---|
| GET | `/api/display/settings` | Actual values, output, resolution, session system, outputs, saved values, and restoration errors |
| GET | `/api/display/outputs` | Active outputs, their orientations and resolutions, and supported orientations |
| PUT | `/api/display/orientation` | `{"rotation":90}`; optionally include `output` and `fit_mode` to apply them in one operation |
| PUT | `/api/display/fit-mode` | `{"fit_mode":"contain"}`, or `cover` or `stretch` |
| POST | `/api/display/reset` | No body for the saved output, or `{"rotation":0,"output":"<discovered-output>"}` |

If the display cannot be accessed, settings returns unavailable values as `null` with a clear message, instead of
presenting the saved orientation as the actual one. Changes with unsupported values or a missing output are rejected.
User input is not passed to a shell; display commands use argument lists and a timeout.

### Verification on the Physical Display

Local tests cover output discovery, simulated disconnection and reconnection, saving, restoration, rollback on failure,
invalid values, and authentication. Real MPV tests use the `null` video output with portrait and landscape images
and videos, including changes during playback and while paused.
Flutter tests cover previews, applying settings, resets, errors, and a 320-pixel-wide screen.

These tests do not verify actual screen rotation, hardware acceleration, or performance on the Pi. Before accepting
the update, test 9:16 and 16:9 clips and portrait and landscape images on the device with all three fitting modes;
change orientation during playback and while paused, close the dashboard, reconnect the screen, and reboot
the device to verify restoration and smooth playback. Actual Pi reboot and HDMI disconnection tests have not been performed locally.

Technical references: [MPV options](https://mpv.io/manual/stable/),
[the wlr-randr tool](https://gitlab.freedesktop.org/emersion/wlr-randr),
[the xrandr manual](https://www.x.org/releases/current/doc/man/man1/xrandr.1.xhtml),
[Raspberry Pi configuration and autostart](https://www.raspberrypi.com/documentation/computers/configuration.html).


### Running the Server over SSH with Wayland

Connect as the user logged in to the Pi desktop, such as `admin`. The desktop session must be running;
SSH does not create a new Wayland session. Stop the old server instance, then run:

```bash
cd /home/admin/werbungen/digital_signage
git pull --ff-only origin enhancment
backend/.venv/bin/python backend/run.py
```

This fix affects only the server; rebuilding Flutter is not required. If the session is not discovered, check over
SSH as the same user (the following commands do not display the password):

```bash
whoami
printf 'session=%s runtime=%s wayland=%s display=%s\n' "$XDG_SESSION_TYPE" "$XDG_RUNTIME_DIR" "$WAYLAND_DISPLAY" "$DISPLAY"
find "/run/user/$(id -u)" -maxdepth 1 -type s -name 'wayland-*' -print
```

If multiple sessions exist, specify the correct socket name shown by the check, then start the server in the same
terminal after `export WAYLAND_DISPLAY=<actual-socket-name>` and
`export XDG_RUNTIME_DIR=/run/user/$(id -u)`; do not assume the name is `wayland-0` or `wayland-1`.
If an explicit `DISPLAY` points to an X11 session or SSH X forwarding, the server respects it; when targeting
local Wayland, explicitly set the correct `WAYLAND_DISPLAY`. If the session is discovered but outputs cannot be accessed,
check that `wlr-randr` is installed and that the compositor supports the output management protocol.

Connection variable reference: [official Wayland documentation](https://wayland.freedesktop.org/docs/html/apb.html).


### If the Server Was Previously Started with sudo

Logging in over SSH as `admin` and then running `sudo python ...` runs Python as root, not as admin.
That process cannot use automatic discovery of admin's session. The launch script and Uvicorn entry point
reject running the server as root with a direct message, before creating runtime files.

First, stop the old server with Ctrl+C in the terminal running it. If you opened a `sudo -i` or
`sudo su` session, use `exit` to return to admin, or open a new SSH connection as admin.
From the admin session, repair ownership once for the current project, then start the server without sudo:

```bash
sudo chown -R admin:"$(id -gn admin)" /home/admin/werbungen/digital_signage
cd /home/admin/werbungen/digital_signage
backend/.venv/bin/python backend/run.py
```

The ownership command does not delete the password, playlists, or media; it restores ownership to the user who
runs the server. The path above is specific to the current installation. sudo remains necessary for system tasks such as installing
packages, while the project server and player run as the desktop user.


### Playback Only Works After Stopping lightdm

For this case, use the graphical display session for both MPV and screen orientation management. Stopping lightdm may
terminate the compositor and Wayland session; direct DRM output may then be able to display media, but there is
no session left for `wlr-randr` to manage. These are two different mechanisms for accessing the screen.

When Wayland is discovered on Linux, the server explicitly configures MPV with:

```text
--vo=gpu --gpu-api=opengl --gpu-context=wayland
```

The player uses a fullscreen window inside the compositor, and rotation commands apply to the output of the same session.
If opening a Wayland window fails, it does not retry with DRM output. MPV errors and warnings appear in the
server terminal, with terminal keyboard input and the recurring playback status line disabled.
This change does not affect the default output selection on macOS or X11.

On the Pi, stop the current project server first, then run over SSH as admin:

```bash
sudo systemctl start lightdm
```

Wait for the desktop to appear on the screen, and log in as admin if a login screen appears.
The service being active alone does not mean that a Wayland session exists for admin; a login screen alone is not enough.
Then update and start the server **without sudo**:

```bash
cd /home/admin/werbungen/digital_signage
git fetch origin
git switch enhancment
git pull --ff-only origin enhancment
backend/.venv/bin/python backend/run.py
```

Test starting media playback and rotating the screen while lightdm and the desktop session remain running. This
update does not require a Flutter build. Testing on the physical Pi is still required; local tests verify launch arguments
and MPV with null output, but do not prove that the Wayland window appeared over HDMI.

If the screen stays black, keep the server terminal visible and copy the MPV errors shown when playback starts,
along with the results of the following commands while lightdm is running:

```bash
whoami
systemctl is-active lightdm
loginctl list-sessions
mpv --version
mpv --gpu-context=help
```

Output documentation: [gpu-context in the MPV manual](https://mpv.io/manual/stable/#options-gpu-context).
