# AgyQuotaBar

A lightweight native macOS SwiftUI menu bar app for monitoring **Google Antigravity (`agy`)** model quotas (7-day & 5-hour rolling windows) with zero extra token usage.

## Features

- **Native macOS Menu Bar App** (`LSUIElement = true`, no Dock icon, SwiftUI + AppKit, zero third-party dependencies).
- **Monochrome Template Menu Bar Icons** (matches native Wi-Fi / Battery icons):
  - **Micro Progress Bars**: Antigravity mark + single or dual micro bars (`5h` & `7d`).
  - **Compact Typography**: Antigravity mark + stacked `5h` / `7d` or single compact percentage.
- **Bento Dashboard Popover**:
  - Account strip with email masking toggle, plan badge, and live relative sync timestamp.
  - 2-column Bento cards for `Gemini` and `Claude & GPT` (`3p`) quota buckets with reset countdowns and elapsed-time markers.
  - Switch between **Used %** and **Remaining %**.
- **Official Hook + Background Auto-Sync**:
  - Real-time sync when using `agy` CLI via the official `statusLine` hook.
  - Configurable background auto-sync (`Off` / `5m` / `15m` / `30m`) and one-click manual refresh (zero token consumption), ideal when using Antigravity through T3 Code or other ACP clients.
- **Launch at Login** via per-user LaunchAgent.

## Requirements

- macOS 13.0+ (Apple Silicon or Intel)
- Swift Command Line Tools (`swiftc`, `iconutil`)
- [Antigravity CLI (`agy`)](https://antigravity.google) signed in

## Quick Install

```bash
git clone https://github.com/ajie5419/AgyQuotaBar.git
cd AgyQuotaBar
chmod +x install.sh
./install.sh
```

This will:
1. Install `statusline-cache.sh` and `refresh-quota.py` into `~/.gemini/antigravity-cli/`.
2. Register the `statusLine` hook in `~/.gemini/antigravity-cli/settings.json` (with `stack_with_default: true`).
3. Compile `AgyQuotaBar.app` (with `AppIcon.icns`), install it to `/Applications/AgyQuotaBar.app`, and launch it.

## License

MIT
