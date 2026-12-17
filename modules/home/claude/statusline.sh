# Claude Code status line mirroring starship's "bracketed-segments" preset.
input=$(cat)
cwd=$(echo "$input" | jq -r '.workspace.current_dir // .cwd // empty')
model=$(echo "$input" | jq -r '.model.display_name // empty')
used=$(echo "$input" | jq -r '.context_window.used_percentage // empty')

# Directory, truncated like starship (home -> ~)
dir="${cwd/#$HOME/\~}"

out=$(printf '\033[1;36m[%s]\033[0m' "$dir")

if [ -n "$cwd" ] && git -C "$cwd" --no-optional-locks rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  branch=$(git -C "$cwd" --no-optional-locks symbolic-ref --short HEAD 2>/dev/null \
    || git -C "$cwd" --no-optional-locks rev-parse --short HEAD 2>/dev/null)
  out="$out $(printf '\033[1;35m[%s]\033[0m' "$branch")"

  porcelain=$(git -C "$cwd" --no-optional-locks status --porcelain 2>/dev/null)
  st=""
  echo "$porcelain" | grep -q '^??' && st="${st}?"
  echo "$porcelain" | grep -q '^.[MD]' && st="${st}!"
  echo "$porcelain" | grep -q '^[MADRC]' && st="${st}+"
  [ -n "$st" ] && out="$out $(printf '\033[1;31m[%s]\033[0m' "$st")"
fi

[ -n "$model" ] && out="$out $(printf '\033[1;33m[%s]\033[0m' "$model")"
if [ -n "$used" ]; then
  tok=$(echo "$input" | jq -r '.context_window.total_input_tokens // empty')
  size=$(echo "$input" | jq -r '.context_window.context_window_size // empty')
  ctx=$(printf '%.0f%%' "$used")
  if [ -n "$tok" ] && [ -n "$size" ]; then
    ctx="$ctx $(awk -v t="$tok" -v s="$size" 'function k(n){return n>=1000?sprintf("%.0fk",n/1000):sprintf("%d",n)} BEGIN{printf "%s/%s",k(t),k(s)}')"
  elif [ -n "$tok" ]; then
    ctx="$ctx $(awk -v t="$tok" 'BEGIN{printf (t>=1000?"%.0fk":"%d"), (t>=1000?t/1000:t)}')"
  fi
  out="$out $(printf '\033[1;32m[ctx %s]\033[0m' "$ctx")"
fi

printf '%s\n' "$out"
