# Install

## Requirements

- macOS 14 or later
- At least one local client installed and logged in:
  - [Claude Code](https://claude.com/claude-code) for Claude chat models and Voice
  - [Codex](https://developers.openai.com/codex/) or the ChatGPT desktop app for GPT chat models
- Swift 6 toolchain (Xcode command-line tools) to build

## Install the app

1. Download the latest `LLM-Proxy-<version>.zip` from the
   [Releases](https://github.com/zeus-12/llm-proxy/releases) page.
2. Unzip it and move **LLM Proxy.app** to `/Applications`.
3. Open it the first time using **one of the two workarounds below**.
4. It launches into the menu bar (no Dock icon) — click the icon to use it.

### "LLM Proxy can't be opened" — why, and how to get past it

macOS tags anything downloaded from the internet with a *quarantine* flag, and
**Gatekeeper refuses to open apps that aren't signed and notarized by a paid
Apple Developer account** ($99/yr — which this app doesn't have). So on first
launch you'll see a warning like *"Apple could not verify LLM Proxy is free of
malware."* The app is fine; it just isn't notarized. Get past it either way:

- **Right-click** (or Control-click) the app in Finder → **Open** → **Open** again
  in the dialog. macOS remembers this and won't ask again.
- **Or** clear the quarantine flag from the terminal once:

  ```bash
  xattr -dr com.apple.quarantine "/Applications/LLM Proxy.app"
  ```

You only have to do this once, right after installing (or after each update).

## Build and run from source

```bash
swift build -c release
./.build/release/LLMProxy &
```

Or for development:

```bash
swift run
```

It launches as a **menu-bar app** — no Dock icon, no window. Click the icon in the
menu bar to start, stop, configure, or open help for each endpoint.
All endpoints start off disabled. Turn on whichever endpoint you want; its state
persists across app launches. API-key protection is optional and configured per
endpoint in Settings.

To stop it: `pkill -f LLMProxy`.
