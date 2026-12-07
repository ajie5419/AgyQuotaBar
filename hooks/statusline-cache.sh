#!/usr/bin/env python3
"""
Antigravity CLI statusLine hook:
Reads the live status JSON from stdin, merges the account's quota snapshot
into ~/.cache/agy-quota/accounts.json atomically, and outputs nothing so
`stack_with_default: true` preserves the built-in CLI status line.
"""
import json
import os
import sys
import tempfile
from datetime import datetime, timezone

CACHE_DIR = os.path.expanduser("~/.cache/agy-quota")
ACCOUNTS_FILE = os.path.join(CACHE_DIR, "accounts.json")
LATEST_FILE = os.path.join(CACHE_DIR, "latest.json")


def atomic_write_json(path: str, payload: dict) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    fd, tmp_path = tempfile.mkstemp(dir=os.path.dirname(path), prefix=".tmp-", suffix=".json")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(payload, f, ensure_ascii=False, indent=2)
        os.replace(tmp_path, path)
    except Exception:
        try:
            os.unlink(tmp_path)
        except OSError:
            pass


def main() -> None:
    try:
        raw = sys.stdin.read()
        if not raw.strip():
            return
        data = json.loads(raw)
        if not isinstance(data, dict):
            return

        now_iso = datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")
        data["_updated_at"] = now_iso
        atomic_write_json(LATEST_FILE, data)

        email = (data.get("email") or "").strip()
        plan_tier = (data.get("plan_tier") or "").strip()
        quota = data.get("quota") or {}
        model = data.get("model") or {}

        # Skip transient startup payloads before authentication/quota is loaded
        if not email and not quota:
            return
        if not email:
            email = "unknown@account"

        store = {"active_email": email, "updated_at": now_iso, "accounts": {}}
        if os.path.exists(ACCOUNTS_FILE):
            try:
                with open(ACCOUNTS_FILE, "r", encoding="utf-8") as f:
                    existing = json.load(f)
                if isinstance(existing, dict) and isinstance(existing.get("accounts"), dict):
                    store["accounts"] = existing["accounts"]
            except Exception:
                pass

        prev = store["accounts"].get(email, {})
        # Keep previous quota buckets if current payload temporarily omits quota
        merged_quota = quota if quota else prev.get("quota", {})

        store["active_email"] = email
        store["updated_at"] = now_iso
        store["accounts"][email] = {
            "email": email,
            "plan_tier": plan_tier or prev.get("plan_tier", ""),
            "model_display_name": model.get("display_name") if isinstance(model, dict) else prev.get("model_display_name", ""),
            "quota": merged_quota,
            "updated_at": now_iso,
        }

        atomic_write_json(ACCOUNTS_FILE, store)
    except Exception:
        # Never fail so agy CLI never disables the statusLine hook
        pass


if __name__ == "__main__":
    main()
