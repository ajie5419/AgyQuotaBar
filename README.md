# AgyQuotaBar

A lightweight native macOS SwiftUI menu bar app for monitoring **Google Antigravity (`agy`)** and **OpenAI Codex (`codex`)** model quotas with zero extra token usage.

## Features

- **Dual Provider Support**:
  - **Antigravity (`agy`)**: Tracks `Gemini` and `Claude / GPT` (`3p`) 7-day & 5-hour rolling quotas via the official `statusLine` hook.
  - **Codex (`codex`)**: Fetches ChatGPT / Codex rate limits via the official `codex app-server` JSON-RPC (`account/rateLimits/read`), with zero token consumption.
- **Liquid Glass Popover UI**:
  - Adaptive light/dark translucent glass cards with ring gauges, per-window reset countdowns, and segmented micro-bars.
  - Clean provider tabs (`Antigravity | Codex | Settings`) and floating bottom dock.
- **Monochrome Native Menu Bar Icons** (`isTemplate = true`):
  - **Micro Progress Bars**: Provider mark + single or dual micro bars (`5h` & `7d`).
  - **Compact Typography**: Provider mark + stacked `5h` / `7d` or single compact percentage.
  - Independent settings for **Menu Bar Source** (`Antigravity` / `Codex`), **Model Filter** (`Gemini` / `Claude/GPT` / `Auto Peak`, keeping `5h` and `7d` strictly on the same model), and **Window Mode** (`5h` / `7d` / `Both`).
- **Battery & Performance Optimized**:
  - Zero timer wakeups & zero `NSImage` redraws while popover is closed.
  - Automatically pauses background sync on screen sleep / system sleep and throttles to ≥30m in macOS Low Power Mode.
  - `mtime`-gated background file loading with 200ms directory-watch debouncing and non-blocking async subprocess handling.
- **Launch at Login** via per-user LaunchAgent.

## Requirements

- macOS 13.0+ (Apple Silicon or Intel)
- Swift Command Line Tools (`swiftc`, `iconutil`)
- [Antigravity CLI (`agy`)](https://antigravity.google) and/or [Codex CLI (`codex`)](https://github.com/openai/codex) signed in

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
3. Compile `AgyQuotaBar.app` (bundling `AppIcon.icns`, `refresh-quota.py`, and `refresh-codex-quota.py`), install it to `/Applications/AgyQuotaBar.app`, and launch it.

## License

MIT
