#!/usr/bin/env python3
"""
Fetches Codex (ChatGPT) rate limits with zero token usage through the official
`codex app-server` JSON-RPC method `account/rateLimits/read`, and writes a
normalized snapshot to ~/.cache/agy-quota/codex.json.
"""
import base64
import json
import os
import select
import shutil
import subprocess
import sys
import tempfile
import time
from datetime import datetime, timezone

CACHE_DIR = os.path.expanduser("~/.cache/agy-quota")
OUT_FILE = os.path.join(CACHE_DIR, "codex.json")
AUTH_FILE = os.path.expanduser("~/.codex/auth.json")
TIMEOUT_SECONDS = 15.0


def find_codex() -> str:
    candidates = [
        "/opt/homebrew/bin/codex",
        "/usr/local/bin/codex",
        os.path.expanduser("~/.local/bin/codex"),
        shutil.which("codex") or "",
    ]
    for path in candidates:
        if path and os.path.isfile(path) and os.access(path, os.X_OK):
            return path
    return ""


def read_identity() -> dict:
    """Reads email / plan from the local id_token claims (no network)."""
    info = {"email": "", "plan_type": ""}
    try:
        with open(AUTH_FILE, "r", encoding="utf-8") as f:
            auth = json.load(f)
        id_token = (auth.get("tokens") or {}).get("id_token") or ""
        if id_token.count(".") >= 2:
            payload = id_token.split(".")[1]
            payload += "=" * (-len(payload) % 4)
            claims = json.loads(base64.urlsafe_b64decode(payload))
            info["email"] = claims.get("email") or ""
            auth_claim = claims.get("https://api.openai.com/auth") or {}
            info["plan_type"] = auth_claim.get("chatgpt_plan_type") or ""
    except Exception:
        pass
    return info


def query_rate_limits(codex_bin: str) -> dict:
    env = os.environ.copy()
    env["PATH"] = ":".join([
        "/opt/homebrew/bin", "/usr/local/bin", os.path.expanduser("~/.local/bin"),
        "/usr/bin", "/bin", env.get("PATH", ""),
    ])
    proc = subprocess.Popen(
        [codex_bin, "app-server"],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        text=True,
        bufsize=1,
        env=env,
        cwd=os.path.expanduser("~"),
    )

    def send(obj):
        proc.stdin.write(json.dumps(obj) + "\n")
        proc.stdin.flush()

    try:
        send({"jsonrpc": "2.0", "id": 1, "method": "initialize",
              "params": {"clientInfo": {"name": "agyquotabar", "version": "1.0"}}})
        send({"jsonrpc": "2.0", "method": "initialized", "params": {}})
        send({"jsonrpc": "2.0", "id": 2, "method": "account/rateLimits/read", "params": None})

        deadline = time.time() + TIMEOUT_SECONDS
        while time.time() < deadline:
            ready, _, _ = select.select([proc.stdout], [], [], 0.3)
            if not ready:
                if proc.poll() is not None:
                    break
                continue
            line = proc.stdout.readline()
            if not line:
                break
            try:
                msg = json.loads(line)
            except Exception:
                continue
            if msg.get("id") == 2:
                if "error" in msg:
                    raise RuntimeError((msg["error"] or {}).get("message") or "Codex 接口返回错误")
                return msg.get("result") or {}
        raise RuntimeError("Codex 额度查询超时")
    finally:
        try:
            proc.kill()
            proc.wait(timeout=2)
        except Exception:
            pass


def normalize(result: dict, identity: dict) -> dict:
    by_id = result.get("rateLimitsByLimitId") or {}
    if not by_id and result.get("rateLimits"):
        rl = result["rateLimits"]
        by_id = {rl.get("limitId") or "codex": rl}

    limits = []
    plan_type = identity.get("plan_type") or ""
    for limit_id, rl in by_id.items():
        if not isinstance(rl, dict):
            continue
        plan_type = rl.get("planType") or plan_type
        for slot in ("primary", "secondary"):
            win = rl.get(slot)
            if not isinstance(win, dict):
                continue
            limits.append({
                "id": f"{limit_id}-{slot}",
                "limit_id": limit_id,
                "limit_name": rl.get("limitName"),
                "window_minutes": win.get("windowDurationMins"),
                "used_percent": win.get("usedPercent"),
                "resets_at": win.get("resetsAt"),
            })

    reset_credits = result.get("rateLimitResetCredits") or {}
    return {
        "email": identity.get("email") or "",
        "plan_type": plan_type,
        "updated_at": datetime.now(timezone.utc).isoformat().replace("+00:00", "Z"),
        "limits": limits,
        "reset_credits_available": reset_credits.get("availableCount"),
    }


def atomic_write_json(path: str, payload: dict) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    fd, tmp_path = tempfile.mkstemp(dir=os.path.dirname(path), prefix=".tmp-codex-", suffix=".json")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(payload, f, ensure_ascii=False, indent=2)
        os.replace(tmp_path, path)
    except Exception:
        try:
            os.unlink(tmp_path)
        except OSError:
            pass
        raise


def main() -> int:
    codex_bin = find_codex()
    if not codex_bin:
        print("未找到 codex 命令", file=sys.stderr)
        return 2
    if not os.path.exists(AUTH_FILE):
        print("Codex 未登录", file=sys.stderr)
        return 3
    try:
        result = query_rate_limits(codex_bin)
    except Exception as exc:
        print(f"Codex 同步失败：{exc}", file=sys.stderr)
        return 1
    atomic_write_json(OUT_FILE, normalize(result, read_identity()))
    return 0


if __name__ == "__main__":
    sys.exit(main())
