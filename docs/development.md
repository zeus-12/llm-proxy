# Development

- Pure SwiftUI / AppKit / Network / Foundation — no external dependencies.
- If runtime behavior ever contradicts your source edits, do a clean build:
  `rm -rf .build && swift build`. Incremental builds occasionally don't relink.

## Releasing

Releases are tag-driven. One command from a clean `main` cuts a release:

```bash
./Scripts/release.sh 0.1.1
```

It verifies you're on `main` with a clean tree, pushes `main`, then creates and
pushes the `v0.1.1` tag. Pushing that tag triggers
[`.github/workflows/release.yml`](../.github/workflows/release.yml), which builds a
universal `LLM Proxy.app` on a macOS runner and publishes it as a GitHub
Release with the zip attached. The **git tag is the single source of truth** for
the version.

To build a test artifact without publishing, run the workflow manually from the
**Actions** tab (it builds and uploads an artifact but creates no Release).

> First-time setup:
>
> - The workflow file must already be on `main` before the first tag, or the tag
>   triggers nothing.
> - **Settings → Actions → General → Workflow permissions** must be set to **Read
>   and write** so the release can be created.
> - Pushing any file under `.github/workflows/` needs a token with the `workflow`
>   scope. If `git push` is rejected with *"refusing to allow an OAuth App to
>   create or update workflow ... without `workflow` scope"*, add it once with:
>   ```bash
>   gh auth refresh -h github.com -s workflow
>   ```
