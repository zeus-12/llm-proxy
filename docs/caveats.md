# Honest caveats

- **Terms of service.** This routes a Claude Code subscription through a
  general-purpose API endpoint. That's in tension with Anthropic's terms, which
  license the subscription for use *through* their client — not as a redistributable
  gateway. Use it for yourself, at your own risk.
- **Codex uses a documented integration boundary.** GPT requests use Codex's local
  app-server protocol and your existing Codex authentication. The server stays on
  `127.0.0.1`; do not expose it to untrusted users.
- **Codex app-server is experimental.** OpenAI documents the protocol for rich
  client integrations, but its shape may change between Codex releases.
- **These are agents, not raw APIs.** Output comes from the local Claude Code or
  Codex harness and is translated to Chat Completions, so it is not byte-for-byte
  identical to either provider's hosted API.
- **Per-request token floor.** Coding clients carry baseline context, which counts
  against subscription usage even for short replies.
