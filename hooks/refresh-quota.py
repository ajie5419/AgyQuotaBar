#!/usr/bin/env python3
"""
Triggers a zero-token live quota refresh by briefly starting `agy` in a PTY
until the official statusLine hook writes a fresh payload containing `quota`,
then terminates the temporary process cleanly.
"""
import json
import os
import pty
import select
import shutil
import signal
import subprocess
import sys
import time

CACHE_DIR = os.path.expanduser("~/.cache/agy-quota")
LATEST_FILE = os.path.join(CACHE_DIR, "latest.json")
TIMEOUT_SECONDS = 15.0


def find_agy() -> str:
    candidates = [
        os.path.expanduser("~/.local/bin/agy"),
        "/opt/homebrew/bin/agy",
        "/usr/local/bin/agy",
        shutil.which("agy") or "",
    ]
    for path in candidates:
        if path and os.path.isfile(path) and os.access(path, os.X_OK):
            return path
    return ""


def has_fresh_quota(before_mtime: float) -> bool:
    if not os.path.exists(LATEST_FILE):
        return False
    try:
        if os.path.getmtime(LATEST_FILE) <= before_mtime:
            return False
        with open(LATEST_FILE, "r", encoding="utf-8") as f:
            data = json.load(f)
        return bool(data.get("quota"))
    except Exception:
        return False


def main() -> int:
    agy_bin = find_agy()
    if not agy_bin:
        print("未找到 agy 命令", file=sys.stderr)
        return 2

    before_mtime = os.path.getmtime(LATEST_FILE) if os.path.exists(LATEST_FILE) else 0.0
    env = os.environ.copy()
    extra_paths = [
        os.path.expanduser("~/.local/bin"),
        "/opt/homebrew/bin",
        "/usr/local/bin",
        "/usr/bin",
        "/bin",
    ]
    env["PATH"] = ":".join(extra_paths + [env.get("PATH", "")])

    master, slave = pty.openpty()
    proc = subprocess.Popen(
        [agy_bin],
        stdin=slave,
        stdout=slave,
        stderr=slave,
        env=env,
        close_fds=True,
        start_new_session=True,
    )
    os.close(slave)

    updated = False
    try:
        deadline = time.time() + TIMEOUT_SECONDS
        while time.time() < deadline:
            r, _, _ = select.select([master], [], [], 0.15)
            if r:
                try:
                    os.read(master, 4096)
                except OSError:
                    break
            if has_fresh_quota(before_mtime):
                # Brief grace period so accounts.json finishes atomic rename
                time.sleep(0.1)
                updated = True
                break
            if proc.poll() is not None:
                break
    finally:
        try:
            os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
        except OSError:
            pass
        try:
            proc.wait(timeout=2)
        except Exception:
            try:
                os.killpg(os.getpgid(proc.pid), signal.SIGKILL)
            except OSError:
                pass
        try:
            os.close(master)
        except OSError:
            pass

    if not updated:
        print("同步超时，请确认 agy 已登录", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
