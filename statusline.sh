#!/bin/bash
# statusline.sh — wieloliniowy Claude Code status

input=$(cat)

# printf "%.1f" czyta liczby wg locale: przy pl_PL "23.5" to błąd (separator to przecinek)
unset LC_ALL
export LC_NUMERIC=C

# Pola z JSON
session_id=$(echo "$input" | jq -r '.session_id // ""')
cwd=$(echo "$input" | jq -r '.workspace.current_dir // .cwd // ""')
model=$(echo "$input" | jq -r '.model.display_name // ""')
effort=$(echo "$input" | jq -r '.effort.level // ""')
# context_window_size bywa fałszywe (1M przy faktycznym oknie 400k), więc go nie pokazujemy;
# used_percentage liczy Claude Code od prawdziwego okna
used_pct=$(echo "$input" | jq -r '.context_window.used_percentage // 0')
used_tokens=$(echo "$input" | jq -r '.context_window.total_input_tokens // 0')
# Cache ostatniego wywołania API: read = ciepły (trafienie), creation = zimny (zapis do cache)
cache_warm=$(echo "$input" | jq -r '.context_window.current_usage.cache_read_input_tokens // 0')
cache_cold=$(echo "$input" | jq -r '.context_window.current_usage.cache_creation_input_tokens // 0')
cost_usd=$(echo "$input" | jq -r '.cost.total_cost_usd // 0')
duration_ms=$(echo "$input" | jq -r '.cost.total_duration_ms // 0')
rl_5h_pct=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // ""')
rl_5h_reset=$(echo "$input" | jq -r '.rate_limits.five_hour.resets_at // ""')
rl_7d_pct=$(echo "$input" | jq -r '.rate_limits.seven_day.used_percentage // ""')
rl_7d_reset=$(echo "$input" | jq -r '.rate_limits.seven_day.resets_at // ""')

cache_ttl=$(echo "$input" | jq -r '.prompt_cache.ttl // ""')
cache_expires=$(echo "$input" | jq -r '.prompt_cache.expires_at // ""')

[ -z "$cwd" ] && cwd=$(pwd)

# Format tokenów jako k/M
fmt_tokens() {
  awk -v n="$1" 'BEGIN {
    if (n >= 1000000) printf "%.1fM", n/1000000
    else if (n >= 1000) printf "%.0fk", n/1000
    else printf "%d", n
  }'
}

# Odliczanie do resetowania (epoch → human)
fmt_countdown() {
  local diff=$(( $1 - $(date +%s) ))
  [ "$diff" -le 0 ] && echo "now" && return
  local d=$(( diff / 86400 ))
  local h=$(( (diff % 86400) / 3600 ))
  local m=$(( (diff % 3600) / 60 ))
  if [ "$d" -gt 0 ]; then printf "%dd %dhr %dm" "$d" "$h" "$m"
  elif [ "$h" -gt 0 ]; then printf "%dhr %dm" "$h" "$m"
  else printf "%dm" "$m"; fi
}

# ── Wskaźnik nagrywania (mod recording-mode; bez moda nic się nie pokazuje) ─
rec=""
case "$(cat "$HOME/.claude/mods-data/recording-mode/state.json" 2>/dev/null)" in
  *'"mode":"strict"'*) rec='\033[1;31m● REC STRICT\033[0m | ' ;;
  *'"mode":"on"'*)     rec='\033[1;31m● REC ON\033[0m | ' ;;
esac

# ── Linia 1: Context | Model | Thinking ──────────────────────────────────
BAR_W=30
pct_int=$(printf '%.0f' "$used_pct")
filled=$(( pct_int * BAR_W / 100 ))
[ "$filled" -gt "$BAR_W" ] && filled=$BAR_W
bar=""
for i in $(seq 1 $BAR_W); do
  [ "$i" -le "$filled" ] && bar+="█" || bar+="░"
done

if [ "$pct_int" -ge 80 ]; then ctx_col='\033[0;31m'
elif [ "$pct_int" -ge 50 ]; then ctx_col='\033[0;33m'
else ctx_col='\033[2;37m'; fi

used_fmt=$(fmt_tokens "$used_tokens")

printf '%b' "$rec"
printf "Context: [${ctx_col}%s\033[0m] %s (%d%%)" "$bar" "$used_fmt" "$pct_int"
[ -n "$model" ] && printf " | Model: \033[0;36m%s\033[0m" "$model"
[ -n "$effort" ] && printf " | Thinking: \033[0;33m%s\033[0m" "$effort"
printf "\n"

# ── Linia 2: ID sesji | gałąź git ────────────────────────────────────────
user_host="$(whoami).$(hostname -s)"
today=$(date +%Y-%m-%d)

if [ -n "$session_id" ]; then GIT_CACHE="/tmp/cc-git-${session_id}.cache"
else GIT_CACHE="/tmp/cc-git-nosession.cache"; fi

cache_age=999999
[ -f "$GIT_CACHE" ] && cache_age=$(( $(date +%s) - $(stat -c %Y "$GIT_CACHE" 2>/dev/null || stat -f %m "$GIT_CACHE" 2>/dev/null || echo 0) ))

if [ "$cache_age" -gt 5 ]; then
  _branch=""
  if git -C "$cwd" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    _branch=$(git -C "$cwd" --no-optional-locks symbolic-ref --short HEAD 2>/dev/null)
    [ -z "$_branch" ] && _branch=$(git -C "$cwd" --no-optional-locks rev-parse --short HEAD 2>/dev/null)
  fi
  printf '%s\n' "$_branch" > "$GIT_CACHE"
fi
branch=""
[ -f "$GIT_CACHE" ] && branch=$(sed -n '1p' "$GIT_CACHE")

cwd_disp=$(echo "$cwd" | awk -F/ '{ if (NF>=2) printf ".../%s/%s", $(NF-1), $NF; else print $0 }')
printf "\033[2;36m⌐ %s/%s\033[0m" "$user_host" "$today"
[ -n "$branch" ] && printf " | \033[2;33m# %s\033[0m" "$branch"
[ -n "$cwd_disp" ] && printf " | \033[0;34m %s\033[0m" "$cwd_disp"
printf "\n"

# ── Linia 3: Czas | Koszt | Cache ────────────────────────────────────────
duration_min=0
[ "$duration_ms" -gt 0 ] && duration_min=$(( duration_ms / 60000 ))

cost_fmt=$(awk -v c="$cost_usd" 'BEGIN { printf "%.2f", c }')

printf "Session: \033[2;37m%dm\033[0m | Cost: \033[0;32m\$%s\033[0m" "$duration_min" "$cost_fmt"

if [ $(( cache_warm + cache_cold )) -gt 0 ]; then
  printf " | Cache: \033[0;31mwarm %s\033[0m / \033[0;34mcold %s\033[0m" \
    "$(fmt_tokens "$cache_warm")" "$(fmt_tokens "$cache_cold")"
fi

# Ile zostało do wygaśnięcia cache (Claude Code podaje TTL i expires_at w prompt_cache)
if [ -n "$cache_expires" ] && [ "$cache_expires" -gt 0 ] 2>/dev/null; then
  if [ "$cache_expires" -gt "$(date +%s)" ]; then
    printf " | TTL %s: \033[0;32m%s\033[0m" "$cache_ttl" "$(fmt_countdown "$cache_expires")"
  else
    printf " | TTL %s: \033[0;31mexpired\033[0m" "$cache_ttl"
  fi
fi

printf "\n"

# ── Linia 4: Rate limity (każde okno może przyjść osobno albo wcale) ─────
parts=()
[ -n "$rl_5h_pct" ] && parts+=("$(printf '5h: \033[0;33m%.1f%%\033[0m' "$rl_5h_pct")")
[ -n "$rl_7d_pct" ] && parts+=("$(printf 'Weekly: \033[0;33m%.1f%%\033[0m' "$rl_7d_pct")")
[ "$rl_7d_reset" -gt 0 ] 2>/dev/null && parts+=("$(printf 'Weekly Reset: \033[2;37m%s\033[0m' "$(fmt_countdown "$rl_7d_reset")")")
[ "$rl_5h_reset" -gt 0 ] 2>/dev/null && parts+=("$(printf '5h Reset: \033[2;37m%s\033[0m' "$(fmt_countdown "$rl_5h_reset")")")
if [ ${#parts[@]} -gt 0 ]; then
  printf '%s' "${parts[0]}"; printf ' | %s' "${parts[@]:1}"; printf '\n'
fi
