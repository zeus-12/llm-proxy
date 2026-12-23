<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/banner-dark.svg">
  <img alt="Many apps joining one proxy that leads to two subscriptions" src="docs/assets/banner-light.svg" width="100%">
</picture>

<h1 align="center">LLM Proxy</h1>

<p align="center"><strong>One subscription. AI in every app.</strong></p>

<p align="center">
  <a href="https://github.com/zeus-12/llm-proxy/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/zeus-12/llm-proxy?color=1f6feb&label=release"></a>
  <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-1f6feb"></a>
  <img alt="macOS 14 or later" src="https://img.shields.io/badge/macOS-14%2B-1f6feb">
</p>

<p align="center">
  <a href="docs/api.md">API</a> ·
  <a href="docs/dictation.md">Dictation</a> ·
  <a href="docs/caveats.md">Caveats</a> ·
  <a href="https://vishnuu.com/blog/the-agent-coding-rabbit-hole#llm-proxy">Blog</a> ·
  <a href="https://github.com/zeus-12/llm-proxy/releases">Releases</a>
</p>

LLM Proxy is a macOS menu bar app that turns your Claude Code and Codex subscriptions into
OpenAI-compatible endpoints on your Mac. Paste the URL into any app that takes a custom OpenAI
endpoint, and it talks to the model through the subscription you already have.

Each provider has its own endpoint, switch, settings and optional API key. Requests never cross
from one provider to the other.

## Install

You need macOS 14 or later, and [Claude Code](https://claude.com/claude-code) or
[Codex](https://developers.openai.com/codex/) (or the ChatGPT desktop app) installed and logged in.

Download the latest zip from [Releases](https://github.com/zeus-12/llm-proxy/releases), move
**LLM Proxy.app** to `/Applications`, then clear the quarantine flag, since the app isn't notarized:

```bash
xattr -dr com.apple.quarantine "/Applications/LLM Proxy.app"
```

[Install](docs/install.md) covers the first launch and building from source.

## How it works

Click the menu bar icon and turn on an endpoint. Then point your app at it:

| Provider | Base URL | Models |
| --- | --- | --- |
| Claude | `http://127.0.0.1:8787/v1` | `sonnet`, `opus`, `haiku`, or any Claude model id |
| Codex | `http://127.0.0.1:17878/v1` | supported GPT-5.6 ids, or any model id your Codex account offers |

```bash
curl http://127.0.0.1:8787/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"model": "sonnet", "messages": [{"role": "user", "content": "Say hi."}]}'
```

> Using a Claude subscription this way is in tension with Anthropic's terms. Use it for yourself, at
> your own risk, and read the [caveats](docs/caveats.md) first.

## Learn more

- [API](docs/api.md): streaming, request options and trying it with curl
- [Dictation](docs/dictation.md): a local voice endpoint for [TypeWhisper](https://github.com/TypeWhisper/typewhisper-mac)
- [Using it beyond your Mac](docs/tunnel.md): tunnels, and why to turn on an API key first
- [Caveats](docs/caveats.md): terms of service, token use and how it differs from the hosted APIs
- [Development](docs/development.md): notes for working on it, and releasing
- [The agentic coding rabbit hole](https://vishnuu.com/blog/the-agent-coding-rabbit-hole#llm-proxy): the blog post LLM Proxy is part of

## License

[MIT](LICENSE)
