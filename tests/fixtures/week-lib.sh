# Shared by the week*.test.sh suites. Source it. A stand-in plays Claude Code, so the
# watcher runs for real and nothing is spent.
here=$(cd "$(dirname "$0")" && pwd)
s="$here/../skills/burn-my-usage/scripts"
tmp=$(mktemp -d)
export BURN_MY_USAGE_HOME="$tmp/home"
home=$BURN_MY_USAGE_HOME
wk="$home/week"
trap 'rm -f "$wk/on" 2>/dev/null; sleep 2; rm -rf "$tmp"' EXIT
unset CLAUDE_CODE_SESSION_ID BMU_SESSION_ID BMU_HOST MSYS_NO_PATHCONV
mkdir -p "$home" "$tmp/code" "$tmp/play"
printf -- '- stop_at: 90\n' >"$home/config.md"
printf '%s\n' "$tmp/code" >"$home/roots.txt"
pass=0 fail=0
check() {
  if eval "$2"; then pass=$((pass + 1)); return; fi
  fail=$((fail + 1))
  printf 'FAIL %s\n' "$1"
  for f in "$wk/log" "$wk/ended"; do [ ! -s "$f" ] || sed 's/^/     | /' "$f"; done
}
escape() { local t=$1; t=${t//\\/\\\\}; t=${t//\"/\\\"}; printf '%s' "$t"; }
prompt() { # session, text: what Claude Code sends a UserPromptSubmit hook
  printf '{"session_id":"%s","hook_event_name":"UserPromptSubmit","cwd":"%s","prompt":"%s"}' "$1" "$(escape "$tmp")" "$(escape "$2")" |
    bash "$s/burn-week.sh"
}
guard() { # session, tool, key, value
  printf '{"session_id":"%s","hook_event_name":"PreToolUse","cwd":"%s","tool_name":"%s","tool_input":{"%s":"%s","content":"x"}}' "$1" "$(escape "$tmp")" "$2" "$3" "$(escape "$4")" |
    bash "$s/guard.sh"
}

# Session number n does what $tmp/play/<n> says, or the last script there is. It gets the real
# arguments, and answers in the shape Claude Code 2.1.353 does.
cat >"$tmp/claude" <<'EOF'
#!/usr/bin/env bash
n=$(($(cat "$PLAY/count" 2>/dev/null || echo 0) + 1))
echo "$n" >"$PLAY/count"
printf '%s\n' "$*" >"$PLAY/args.$n"
echo "${CLAUDECODE:-unset} ${CLAUDE_CODE_SESSION_ID:-unset}" >"$PLAY/env.$n"
sid="" prev=""
for a in "$@"; do case "$prev" in --session-id | --resume) sid=$a ;; esac; prev=$a; done
key=none mode=auto skills='"burn-my-usage:burn-my-usage"' paid=rejected using=false folder=x
now=$(date +%s)
week_reset=$((now + 86400)) five_reset=$((now + 3600))
opening() { printf '{"type":"system","subtype":"init","cwd":"%s","permissionMode":"%s","slash_commands":[%s],"apiKeySource":"%s"}\n' "$folder" "$mode" "$skills" "$key"; }
limits() { # five-hour share, weekly share, status, type, resets
  printf '{"type":"rate_limit_event","rate_limit_info":{"status":"%s","resetsAt":%s,"rateLimitType":"%s","overageStatus":"%s","isUsingOverage":%s,"unifiedWindows":{"five_hour":{"utilization":%s,"resetsAt":%s,"status":"allowed"},"seven_day":{"utilization":%s,"resetsAt":%s,"status":"allowed"}}}}\n' \
    "${3:-allowed}" "${5:-$five_reset}" "${4:-five_hour}" "$paid" "$using" "$1" "$five_reset" "$2" "$week_reset"
}
reply() { printf '{"type":"assistant","message":{"content":[{"type":"text","text":"%s"}]}}\n' "${1:-working}"; }
echo $$ >>"$PLAY/pids"
begin() { bash "$SCRIPTS/start.sh" --run "$sid" >"$PLAY/start.$n" 2>&1; }
end() { [ "${1:-}" != more ] || : >"$(ls -d "$BURN_MY_USAGE_HOME"/runs/*-"$sid"-*)/more"; bash "$SCRIPTS/stop.sh" "$sid" >/dev/null 2>&1; }
usage() { bash "$SCRIPTS/usage.sh" >"$PLAY/usage"; }
work() { # replies for this many seconds, then leaves a file to show it got that far
  local i
  for ((i = 0; i < $1; i++)); do reply; sleep 1; date +%s >"$PLAY/alive.$n"; done
  : >"$PLAY/survived"
}
until_over() { # works until usage.sh says to wrap up, for at most this many seconds
  local i
  for ((i = 0; i < $1; i++)); do reply; sleep 1; usage; grep -q verdict=wrap "$PLAY/usage" && break; done
}
play=$n
while [ ! -f "$PLAY/$play" ]; do play=$((play - 1)); done
. "$PLAY/$play"
EOF
chmod +x "$tmp/claude"
export PLAY="$tmp/play" SCRIPTS="$s" BMU_CLAUDE="$tmp/claude" BMU_WEEK_TICK=0.5 BMU_WEEK_MINUTE=1

scene() { # one script per argument
  local i=1 t
  rm -rf "$wk" "$home/run.lock" "$home/active" "$home/runs" "$home/burn-it-all" "$home/usage.json" "$tmp/play"
  mkdir -p "$tmp/play" "$wk"
  for t in "$@"; do printf '%s\n' "$t" >"$tmp/play/$i"; i=$((i + 1)); done
}
launch() { # the watcher, in the background: its pid is $watcher
  printf '%s\ntest-id\n' "$(date +%s)" >"$wk/on"
  bash "$s/week.sh" watch test-id >/dev/null 2>&1 &
  watcher=$!
}
gone() { # waits for the watcher to end, for at most this many seconds
  local left=${1:-150}
  while kill -0 "$watcher" 2>/dev/null && [ "$left" -gt 0 ]; do sleep 1; left=$((left - 1)); done
  [ "$left" -gt 0 ] || { echo "     | the watcher was still going"; rm -f "$wk/on"; }
  wait "$watcher" 2>/dev/null
}
watch() { launch; gone "${1:-150}"; }
wait_for() { # seconds, condition
  local left=$1
  while [ "$left" -gt 0 ]; do eval "$2" && return 0; sleep 1; left=$((left - 1)); done
  return 1
}
end_strays() { while read -r p; do kill -9 "$p" 2>/dev/null; done <"$tmp/play/pids"; } # this scene's stand-ins
ended() { cat "$wk/ended" 2>/dev/null; }
count() { cat "$tmp/play/count" 2>/dev/null || echo 0; }
mark() { (. "$s/lib.sh"; proc_mark "$1"); } # what week.sh writes beside a session's process id
sid_of() { sed 's/.*--session-id \([^ ]*\).*/\1/' "$tmp/play/args.$1"; }
survived() { [ -e "$tmp/play/survived" ]; }
