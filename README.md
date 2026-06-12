# claude-code-statusline

A Claude Code status line that shows your **plan usage limits** (the 5-hour and 7-day windows) right in the terminal — no more running `/usage` to check how close you are to the wall.

```
user@host:~/dev/myproject [main +2 !1] [Fable 5/high]            [77486 tok] [5h:87% 7d:55%]
```

- **Left:** `user@host`, current directory, git branch with status counts (`+` staged, `!` modified, `-` deleted, `?` untracked, `~` conflicts), current model and effort level.
- **Right (flush to the edge):** current context size in tokens, and your rate-limit usage for the 5-hour and 7-day windows — the same numbers `/usage` shows.
- The percentages turn **yellow at ≥80%** and **red at ≥95%**.

## Why this works

Claude Code lets you replace the status line with your own script ([docs](https://code.claude.com/docs/en/statusline)). The script receives a JSON payload on stdin, and that payload contains more than the docs advertise — including `rate_limits`:

```json
{
  "model": { "id": "claude-fable-5", "display_name": "Fable 5" },
  "effort": { "level": "high" },
  "workspace": { "current_dir": "...", "project_dir": "..." },
  "context_window": {
    "current_usage": {
      "input_tokens": 2,
      "cache_creation_input_tokens": 471,
      "cache_read_input_tokens": 122045
    },
    "used_percentage": 12
  },
  "rate_limits": {
    "five_hour": { "used_percentage": 71, "resets_at": 1781298000 },
    "seven_day": { "used_percentage": 44, "resets_at": 1781665200 }
  },
  "cost": { "total_cost_usd": 10.51, "total_lines_added": 302 },
  "vim": { "mode": "INSERT" }
}
```

(Tip: to see the full payload on your version, temporarily add `tee /tmp/sl.json` inside your status line command.)

## Install

1. Make sure `jq` is installed (`brew install jq`).
2. Save [`statusline.sh`](statusline.sh) somewhere, e.g. `~/.claude/statusline.sh`, and make it executable:

   ```bash
   curl -o ~/.claude/statusline.sh https://raw.githubusercontent.com/rvnikita/claude-code-statusline/main/statusline.sh
   chmod +x ~/.claude/statusline.sh
   ```

3. Point Claude Code at it in `~/.claude/settings.json`:

   ```json
   {
     "statusLine": {
       "type": "command",
       "command": "~/.claude/statusline.sh"
     }
   }
   ```

The status line picks it up on the next refresh — no restart needed.

## Customization

- **Color thresholds:** the `-ge 95` / `-ge 80` checks in `statusline.sh`.
- **Right margin:** the line is padded to `COLUMNS - 5`. If your terminal still clips the right edge, increase the `5`; if the gap looks too wide, decrease it.
- Drop any segment you don't want (tokens, git counts, etc.) — each one is built independently and degrades gracefully when its data is missing.

## Gotchas learned the hard way

These cost some debugging time, so you don't have to repeat them:

1. **The renderer truncates by byte length, escape codes included.** If you pad to the full visible width and then add ANSI colors, the invisible escape bytes push the line over the limit and it gets cut mid-sequence — rendering as scattered garbage characters. This script pads against the byte length of the colored string and only emits escape codes when a threshold is actually hit.
2. **The status line gets slightly less width than `COLUMNS`.** Hence the `-5` safety margin.
3. **`used_percentage` can arrive as a float** like `55.00000000000001`. Round it in `jq`, both for display and because the shell's integer comparison (`-ge`) chokes on floats.

## License

MIT
