#!/bin/bash
# Claude Code status line with plan usage limits.
#
# Left side:  user@host:cwd [git branch + status] [Model/effort]
# Right side: [<context> tok] [5h:<used>% 7d:<used>%]   <- flush right
#
# The 5h/7d percentages are your plan rate-limit windows (same numbers
# /usage shows). They turn yellow at >=80% and red at >=95%.
#
# Requires: jq

input=$(cat)

cwd=$(echo "$input" | jq -r '.workspace.current_dir')
effort=$(echo "$input" | jq -r '.effort.level // empty')
model=$(echo "$input" | jq -r '.model.display_name // .model.id // empty')
# Current context size = input + cache tokens of the last API call
tok=$(echo "$input" | jq -r '(.context_window.current_usage | (.input_tokens + .cache_creation_input_tokens + .cache_read_input_tokens)) // empty' 2>/dev/null)
# Percentages can arrive as floats (55.00000000000001) - round them
rl5=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // null | if . == null then empty else round end')
rl7=$(echo "$input" | jq -r '.rate_limits.seven_day.used_percentage // null | if . == null then empty else round end')

user=$(whoami)
host=$(hostname -s)
cd "$cwd" 2>/dev/null || cd "$HOME"

# --- git: branch + counts of conflicted/staged/modified/deleted/untracked ---
git_info=""
if git rev-parse --git-dir > /dev/null 2>&1; then
  branch=$(git symbolic-ref --short HEAD 2>/dev/null || git rev-parse --short HEAD 2>/dev/null)
  export GIT_OPTIONAL_LOCKS=0
  untracked=$(git ls-files --others --exclude-standard 2>/dev/null | wc -l | tr -d ' ')
  modified=$(git diff --name-only 2>/dev/null | wc -l | tr -d ' ')
  staged=$(git diff --cached --name-only 2>/dev/null | wc -l | tr -d ' ')
  deleted=$(git ls-files --deleted 2>/dev/null | wc -l | tr -d ' ')
  conflicted=$(git ls-files -u 2>/dev/null | cut -f2 | sort -u | wc -l | tr -d ' ')
  git_parts=""
  [ "$conflicted" -gt 0 ] && git_parts="${git_parts} ~${conflicted}"
  [ "$staged" -gt 0 ] && git_parts="${git_parts} +${staged}"
  [ "$modified" -gt 0 ] && git_parts="${git_parts} !${modified}"
  [ "$deleted" -gt 0 ] && git_parts="${git_parts} -${deleted}"
  [ "$untracked" -gt 0 ] && git_parts="${git_parts} ?${untracked}"
  git_info=" [${branch}${git_parts}]"
fi

# --- model/effort: [Fable 5/high] ---
model_info=""
if [ -n "$model" ] && [ -n "$effort" ]; then model_info=" [${model}/${effort}]"
elif [ -n "$model" ]; then model_info=" [${model}]"
elif [ -n "$effort" ]; then model_info=" [${effort}]"
fi

left="${user}@${host}:${cwd}${git_info}${model_info}"

# --- right block: [N tok] [5h:X% 7d:Y%] with color thresholds ---
right=""
[ -n "$tok" ] && right="[${tok} tok]"
if [ -n "$rl5" ] || [ -n "$rl7" ]; then
  esc=$(printf '\033')
  reset="${esc}[0m"
  c5=""; c7=""
  if [ -n "$rl5" ]; then
    if [ "$rl5" -ge 95 ]; then c5="${esc}[31m"; elif [ "$rl5" -ge 80 ]; then c5="${esc}[33m"; fi
  fi
  if [ -n "$rl7" ]; then
    if [ "$rl7" -ge 95 ]; then c7="${esc}[31m"; elif [ "$rl7" -ge 80 ]; then c7="${esc}[33m"; fi
  fi
  # Only wrap in color codes when a threshold is hit - stray escapes count
  # toward the renderer's byte limit and get the line truncated mid-sequence
  s5="5h:${rl5:-?}%"; [ -n "$c5" ] && s5="${c5}${s5}${reset}"
  s7="7d:${rl7:-?}%"; [ -n "$c7" ] && s7="${c7}${s7}${reset}"
  right="${right:+$right }[${s5} ${s7}]"
fi

# --- right-align: pad so the line never exceeds the renderer's width ---
# Claude Code passes COLUMNS but renders the status line a few cells
# narrower, and it truncates by BYTE length (escape codes included),
# so pad against the byte length of $right and keep a safety margin.
cols=${COLUMNS:-0}
[ "$cols" -eq 0 ] && cols=$(tput cols 2>/dev/null || echo 0)
cols=$((cols - 5))

if [ -n "$right" ] && [ "$cols" -gt 0 ]; then
  pad=$((cols - ${#left} - ${#right}))
  if [ "$pad" -gt 0 ]; then
    printf '%s%*s%s' "$left" "$pad" '' "$right"
  else
    printf '%s %s' "$left" "$right"
  fi
else
  printf '%s' "$left"
fi
