# API

In any OpenAI-compatible client, choose one provider:

| Provider | Base URL | API key | Models |
| --- | --- | --- | --- |
| Claude | `http://127.0.0.1:8787/v1` | Optional | `sonnet`, `opus`, `haiku`, or any Claude model id |
| Codex | `http://127.0.0.1:17878/v1` | Optional | supported GPT-5.6 ids, or any model id your Codex account offers |

The GPT-5.6 ids are `gpt-5.6`, `gpt-5.6-sol`, `gpt-5.6-terra` and `gpt-5.6-luna`.

The aliases always mean the newest model of each family. Any other model id is
passed to the CLI as is, and an id that doesn't exist returns HTTP 404 with
`"code": "model_not_found"`.

## Try it with curl

Turn on the endpoint from the menu. The examples below work with API-key
protection left off, which is the default.

Requests that carry a browser `Origin` header are refused with a 403 unless that
origin is allowlisted, so a web page you happen to have open cannot spend your
subscription. curl, the OpenAI SDKs and native clients send no `Origin` and are
unaffected.

Claude, non-streaming:

```bash
curl http://127.0.0.1:8787/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{
    "model": "sonnet",
    "messages": [{"role": "user", "content": "Give me three names for a coffee shop."}]
  }'
```

### Claude request options

Two optional request fields apply to the Claude endpoint only.

| Field | Values | Effect |
| --- | --- | --- |
| `reasoning_effort` | `none`, `minimal`, `low`, `medium`, `high` | `low`/`medium`/`high` set Claude Code's `--effort`. `none`/`minimal` also drop the thinking parameter: models before the 5.5 family then don't think at all, while the 5.5 models (which can't turn thinking off) think briefly at low effort. Left out, Claude Code's default applies (medium). |
| `keep_warm` | `true` | Keeps one started Claude Code process waiting for the next `keep_warm` request with the same model, effort and tools, which saves about half a second before the first token. It costs about 230 MB while it waits and exits after five idle minutes. |

```bash
curl -N http://127.0.0.1:8787/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{
    "model": "haiku",
    "stream": true,
    "reasoning_effort": "none",
    "keep_warm": true,
    "messages": [{"role": "user", "content": "Say hi."}]
  }'
```

Codex, streaming (SSE):

```bash
curl -N http://127.0.0.1:17878/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{
    "model": "gpt-5.6-luna",
    "stream": true,
    "messages": [{"role": "user", "content": "Count from 1 to 5."}]
  }'
```

HTTPie Desktop waits for the transaction to finish before painting its response
pane. To verify incremental SSE delivery, use `curl -N` as above or HTTPie CLI
with `http --stream`.

## How it works

Both Chat endpoints speak OpenAI `/v1/chat/completions` and `/v1/models`. Claude
drives the headless `claude` CLI. Codex keeps one official local `app-server`
process warm—there is no `codex exec` wrapper—and creates an isolated ephemeral
thread per request.

Codex may use hosted web search/browse. Shell execution, file changes, MCP,
apps, skills, and subagents are disabled. Images and caller-defined OpenAI
function tools are supported; function calls are returned to the client and are
never executed by the proxy.

```
Claude client ──HTTP :8787──▶ claude CLI
Codex client  ──HTTP :17878─▶ warm Codex app-server
             ◀──── OpenAI JSON / SSE ────
```
