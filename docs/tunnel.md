# Using it beyond your Mac

The server binds to `127.0.0.1` only. To reach it from another device or a hosted
app, run a local tunnel — it runs on your Mac and forwards to the port:

Before exposing an endpoint through a tunnel, enable **Require API key** in its
Settings and keep that key private. A tunnel is the one case where the loopback
bind stops protecting you.

```bash
ngrok http 8787
# or
cloudflared tunnel --url http://127.0.0.1:8787
```
