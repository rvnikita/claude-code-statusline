# spec

Single-script project: `statusline.sh` is a Claude Code status line command (see [README](README.md) for usage).

Data flow: Claude Code pipes a JSON payload to the script's stdin on every status line refresh → `jq` extracts model, effort, workspace dir, context token usage, and `rate_limits` percentages → the script assembles a left block (identity/git/model) and a right block (tokens + 5h/7d usage with ANSI color thresholds) → output is padded to `COLUMNS - 5`, counting escape-code bytes, so the renderer never truncates it.

Constraints that shape the code are documented in README "Gotchas" (byte-length truncation, width margin, float percentages).
