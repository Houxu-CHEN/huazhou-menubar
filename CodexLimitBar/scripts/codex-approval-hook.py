#!/usr/bin/env python3
"""Record Codex sessions that are waiting for a human tool approval."""

import hashlib
import json
import os
from pathlib import Path
import sys
import tempfile
import time


STATE_DIR = Path.home() / "Library/Application Support/划粥/CodexApprovals"


def main() -> int:
    if len(sys.argv) != 2 or sys.argv[1] not in {"request", "clear"}:
        return 2
    try:
        event = json.load(sys.stdin)
        if not isinstance(event, dict):
            return 0
        session_id = event.get("session_id")
        if not isinstance(session_id, str) or not session_id:
            return 0
        key = hashlib.sha256(session_id.encode("utf-8")).hexdigest()
        path = STATE_DIR / f"{key}.json"
        if sys.argv[1] == "clear":
            path.unlink(missing_ok=True)
            return 0

        STATE_DIR.mkdir(mode=0o700, parents=True, exist_ok=True)
        fd, temporary = tempfile.mkstemp(prefix=".approval-", dir=STATE_DIR)
        try:
            os.fchmod(fd, 0o600)
            with os.fdopen(fd, "w", encoding="utf-8") as output:
                json.dump({"created_at": time.time()}, output)
            os.replace(temporary, path)
        finally:
            if os.path.exists(temporary):
                os.unlink(temporary)
    except (OSError, ValueError, TypeError):
        # Tracking must never block a Codex approval or tool call.
        return 0
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
