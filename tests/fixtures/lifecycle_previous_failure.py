from lifecycle_inputs import respond

respond({
    "ok": True, "status": "started", "after_start": "quit_app",
    "playback": {"title": "current.mkv", "interpolation": True, "target_fps": 60},
    "previous_failure": {"ok": False, "status": "error", "failure_id": "previous-1",
                         "message": "Display refresh rate is unavailable.", "file_title": "previous.mkv",
                         "rate_error": True},
})
