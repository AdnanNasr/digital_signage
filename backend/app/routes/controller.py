import subprocess
from fastapi import HTTPException
from fastapi import APIRouter

controller_router = APIRouter()

@controller_router.post("/system/shutdown", tags=["Controller"])
def shutdown_system():
    try:
        subprocess.run(
            [
                "sudo",
                "-n",
                "/usr/bin/systemctl",
                "--no-block",
                "poweroff"
            ],
            check=True
        )

        return {
            "success": True,
            "message": "System is shutting down"
        }

    except subprocess.CalledProcessError:
        raise HTTPException(
            status_code=500,
            detail="Shutdown failed"
        )