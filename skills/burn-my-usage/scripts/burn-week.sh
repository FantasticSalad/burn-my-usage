#!/usr/bin/env bash
# UserPromptSubmit hook: BURN THE WEEK. The phrase alone starts nothing: it brings back a warning.
# YES BURN THE WEEK, typed in the same session within ten minutes, starts the watcher (week.sh),
# which keeps burn runs going until the weekly limit is used up.
#
# Only the user's own message reaches this hook, so Claude can't start it by claiming they said
# yes. While any burn run is active both phrases are refused, and the guard refuses a run's
# commands that hold the phrase, so a run can't type them into a session of its own.
#
# Every other message costs one bash start and a look or two, and prints nothing.
set -u
IFS= read -r -d '' input || true
# A message in the watcher's session when the watcher isn't running it is the user taking that run
# back: it isn't the watcher's to carry on any more, and its stop line is the user's own again.
f="${BURN_MY_USAGE_HOME:-$HOME/.burn-my-usage}"
if [ -f "$f/week/session" ]; then
  IFS= read -r sid <"$f/week/session"
  re="\"session_id\"[[:space:]]*:[[:space:]]*\"${sid:-none}\""
  if [[ $input =~ $re ]]; then
    . "$(dirname "$0")/lib.sh"
    pid="" mark=""
    [ ! -f "$f/week/pid" ] || { IFS= read -r pid; IFS= read -r mark; } <"$f/week/pid"
    # Running, and still the same process: after a restart the number may be some other program's. One that
    # has only just opened has no mark yet, and this is then the watcher's own first message to it.
    if [ -z "$pid" ] || ! kill -0 "$pid" 2>/dev/null || { [ -n "$mark" ] && [ "$(proc_mark "$pid")" != "$mark" ]; }; then
      rm -f "$f/week/session" "$f/burn-it-all/$sid"
    fi
  fi
fi
case "$input" in *'BURN THE WEEK'*) ;; *) exit 0 ;; esac
. "$(dirname "$0")/lib.sh"

field() { # JSON string field -> REPLY, or ""
  local re="\"$1\"[[:space:]]*:[[:space:]]*\"(([^\"\\\\]|\\\\.)*)\""
  REPLY=""
  [[ $input =~ $re ]] && REPLY=${BASH_REMATCH[1]}
  return 0
}
field prompt
text=$REPLY
# The whole message, give or take spaces and a closing ! or ., and in capitals. A message that
# only mentions the phrase isn't the user saying it.
text=${text#"${text%%[![:space:]]*}"}
text=${text%"${text##*[![:space:]]}"}
text=${text%[.!]}
case "$text" in
  'BURN THE WEEK') step=ask ;;
  'YES BURN THE WEEK' | 'YES, BURN THE WEEK') step=confirm ;;
  *) exit 0 ;;
esac
field session_id
sid=$REPLY
valid_session "$sid" || exit 0

wk="$BMU_HOME/week"
say() { # what the user sees, what Claude is told
  printf '{"systemMessage":"%s","hookSpecificOutput":{"hookEventName":"UserPromptSubmit","additionalContext":"%s"}}\n' "$1" "$2"
  exit 0
}
no() { say "BURN THE WEEK: not started. $1" "The user typed $text and nothing was started: $1 Tell them that in one or two lines and do nothing else."; }

[ "$BMU_HOST" = claude-code ] || no "It needs Claude Code."
[ -f "$BMU_HOME/config.md" ] || no "Run /burn-my-usage setup first."
if [ -f "$wk/on" ] && [[ $(bash "$(dirname "$0")/week.sh" status) == WEEK=on* ]]; then
  no "It is on already. /burn-my-usage status shows how it is going, and /burn-my-usage stop ends it."
fi
# A run of the watcher's that was cut off, by a restart for one, is the watcher's to carry on.
if [ -e "$BMU_HOME/run.lock" ]; then
  owner=$(sed -n 2p "$BMU_HOME/run.lock/owner" 2>/dev/null)
  if [ -z "$owner" ] || [ "$owner" != "$(sed -n 1p "$wk/session" 2>/dev/null)" ] || [ "$owner" = "$sid" ]; then
    no "A burn run is active. Let it finish or stop it, then type the phrase again."
  fi
fi

# With a landing script a run does push something: what the user approved.
lands="no publishing"
[ -z "$(land_script_value)" ] || lands="no publishing. They do push merges you approve, with your landing script"
if [ "$step" = ask ]; then
  mkdir -p "$wk/asked" 2>/dev/null || exit 0
  date +%s >"$wk/asked/$sid" 2>/dev/null || exit 0
  say "BURN THE WEEK uses up everything left of your weekly limit. Read this first: (1) You may have no Claude left for your own work until the weekly limit resets, here or in the apps. If the limit cuts a job off, one or two short sessions finish it after the reset, out of the new week. (2) Turn off paid extra usage in claude.ai Settings > Usage. The watcher stops if it sees that it is on. (3) Sessions run on this computer with no window and nobody watching, one after another, for days if need be. They follow Burn's usual rules: burn/ branches, no deploys, $lands. (4) The computer has to stay on and awake. To go ahead, type YES BURN THE WEEK within ten minutes. To stop it later: /burn-my-usage stop." \
    "The user typed BURN THE WEEK. Nothing has started. Show them this warning in full, because their client may not have: it uses up everything left of the weekly limit, so they may have no Claude for their own work until it resets, here or in the apps; if the limit cuts a job off, one or two short sessions finish it after the reset, out of the new week; paid extra usage must be off in claude.ai Settings > Usage, and the watcher stops if it sees that it is on; sessions run with no window and nobody watching, one after another, under Burn's usual rules: burn/ branches, no deploys, $lands; the computer has to stay on and awake. To go ahead they type YES BURN THE WEEK themselves within ten minutes, and /burn-my-usage stop ends it later. Start nothing and don't type it for them."
fi

asked=$(sed -n 1p "$wk/asked/$sid" 2>/dev/null)
rm -f "$wk/asked/$sid" 2>/dev/null
case "$asked" in "" | *[!0-9]*) asked=0 ;; esac
[ $(($(date +%s) - asked)) -le 600 ] || no "Type BURN THE WEEK first and read the warning. The confirmation counts for ten minutes after it."

id="$(date +%s)-$$"
rm -f "$wk/over" "$wk/stop" "$wk/until" "$wk/beat" "$wk/ended"
printf '%s\n%s\n' "$(date +%s)" "$id" >"$wk/on" || no "Its folder in the burn home can't be written."
# On its own, with nothing of this hook's open, so it outlives the hook and the session.
nohup bash "$(dirname "$0")/week.sh" watch "$id" </dev/null >/dev/null 2>&1 &
for _ in 1 2 3 4 5 6 7 8; do
  [ -s "$wk/beat" ] && break
  sleep 0.5 2>/dev/null || sleep 1
done
if [ ! -s "$wk/beat" ]; then
  rm -f "$wk/on"
  no "The watcher didn't start."
fi
say "BURN THE WEEK is on. It works until your weekly limit is used up or there is nothing left to do, and you can close this session. /burn-my-usage status shows how it is going, and /burn-my-usage stop ends it." \
  "The user confirmed BURN THE WEEK and the watcher has started, in its own process. Tell them in two or three lines: it works until the weekly limit is used up or there is nothing left to do, they can close this session but the computer has to stay on and awake, /burn-my-usage status shows how it is going and /burn-my-usage stop ends it. Do not start a burn run in this session."
