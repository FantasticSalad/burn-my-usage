#!/usr/bin/env bash
# BURN THE WEEK's watcher ends a session that could cost money, that it can't tell about, or that isn't
# under the guard. week.test.sh and week-limits.test.sh have the rest.
#   bash tests/week-money.test.sh
set -u
. "$(dirname "$0")/fixtures/week-lib.sh"

# --- money -------------------------------------------------------------------------------------
# None of these gets as far as a run: a start.sh still going when its session is ended would hold the
# lock for a moment, and the next case would meet it.
long='work 20'
scene "opening; using=true; limits 0.1 0.4; $long"
watch
check "a session on paid extra usage is ended" '! survived && [ "$(count)" = 1 ] && [[ $(ended) == *"using paid extra usage"* ]]'
scene "opening; limits 0.1 0.4; begin; reply; sleep 2; using=true; limits 1 0.4; work 20"
MSYS_NO_PATHCONV=1 watch
check "...if it starts on it halfway, and whatever Git Bash is told about paths" '! survived && [ "$(count)" = 1 ] && [[ $(ended) == *"using paid extra usage"* ]]'
scene "trap '' TERM; opening; using=true; limits 0.1 0.4; $long"
watch
check "...and if it won't end when asked" '! survived && [ "$(count)" = 1 ] && [[ $(ended) == *"using paid extra usage"* ]]'
scene "opening; paid=allowed; limits 0.1 0.4; $long"
watch
check "so is one that could go on to it" '! survived && [ "$(count)" = 1 ] && [[ $(ended) == *"clearly off"* ]]'
scene "key=ANTHROPIC_API_KEY; opening; limits 0.1 0.4; $long"
watch
check "so is one that pays by API key" '! survived && [[ $(ended) == *"pays by API key"* ]]'
scene "key=ANTHROPIC_API_KEY; folder=\$(printf '%030000d' 0); opening; limits 0.1 0.4; $long"
watch
check "...however long its opening line" '! survived && [[ $(ended) == *"pays by API key"* ]]'
scene "limits 0.1 0.4; $long"
watch
check "so is one that doesn't say how it's paid for" '! survived && [[ $(ended) == *"how the session is paid for"* ]]'
scene "opening; $long"
watch
check "so is one that doesn't say what is used" '! survived && [[ $(ended) == *"how much of the limits"* ]]'
scene 'using=true; key=ANTHROPIC_API_KEY; { opening; limits 0.1 0.4; reply; } | sed "s/{\"type\"/{\"v\":2,\"type\"/"; for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25; do echo "{\"v\":2,\"type\":\"assistant\"}"; sleep 1; done; : >"$PLAY/survived"'
watch
check "so is one whose output it can't read" '! survived && [ "$(count)" = 1 ] && [[ $(ended) == *"this version can read"* ]]'
scene "opening; limits 0.1 0.4; reply; sleep 2; rm -f \"\$BURN_MY_USAGE_HOME\"/week/pid*; using=true; limits 0.1 0.4; $long"
watch
check "one on paid usage is ended though no file says which it is" '! survived && [ "$(count)" = 1 ] && [[ $(ended) == *"using paid extra usage"* ]]'
scene "mode=manual; opening; limits 0.1 0.4; $long"
watch
check "so is one that would wait for an answer" '! survived && [[ $(ended) == *"auto mode"* ]]'
scene "skills=; folder=burn-my-usage; opening; limits 0.1 0.4; $long"
watch
check "so is one without the plugin, which is the guard" '! survived && [[ $(ended) == *"isn'"'"'t installed"* ]]'
scene 'opening; limits 0.1 0.4; begin; printf "%s\n" "{\"type\":\"user\",\"message\":\"{\\\"type\\\":\\\"rate_limit_event\\\",\\\"isUsingOverage\\\":true}\"}"; reply "\\\"isUsingOverage\\\":true"; end'
watch
check "text that looks like an event isn't one" '[[ $(ended) == *"nothing left to do"* ]]'
# A real program and not a script: on Windows Git Bash ends those another way. It writes a file after
# ten seconds, if it's still there.
if command -v node >/dev/null 2>&1; then
  native=$tmp/play
  command -v cygpath >/dev/null 2>&1 && native=$(cygpath -m "$native")
  printf '#!/bin/sh\nexec "%s" "%s/native.js" "$@"\n' "$(command -v node)" "$native" >"$tmp/native"
  chmod +x "$tmp/native"
  export PLAY_NATIVE=$native
  program() { # is it on paid usage: true or false
    scene ''
    cat >"$tmp/play/native.js" <<EOF
const fs = require('fs'), out = (o) => fs.writeSync(1, JSON.stringify(o) + '\n'), t = Math.floor(Date.now() / 1000);
out({ type: 'system', subtype: 'init', permissionMode: 'auto', slash_commands: ['burn-my-usage:burn-my-usage'], apiKeySource: 'none' });
out({ type: 'rate_limit_event', rate_limit_info: { status: 'allowed', resetsAt: t + 99, rateLimitType: 'five_hour', overageStatus: 'rejected', isUsingOverage: $1, unifiedWindows: { five_hour: { utilization: 0.1, resetsAt: t + 99 }, seven_day: { utilization: 0.1, resetsAt: t + 999 } } } });
setTimeout(() => fs.writeFileSync(process.env.PLAY_NATIVE + '/survived', ''), 10000);
EOF
  }
  program true
  BMU_CLAUDE="$tmp/native" MSYS_NO_PATHCONV=1 watch 40
  sleep 9
  check "a session that is a program of the system's own is ended too" '! survived && [[ $(ended) == *"using paid extra usage"* ]]'
  program false
  BMU_CLAUDE="$tmp/native" launch
  wait_for 60 '[ -s "$home/usage.json" ]'
  kill -9 "$watcher"
  wait "$watcher" 2>/dev/null
  sleep 10
  check "...and so when its watcher is killed" '[ -s "$home/usage.json" ] && ! survived'
  # And by its start, when nothing that knew it is left. The id is Git Bash's own, which goes on with it.
  program false
  "$tmp/native" >/dev/null 2>&1 &
  stray=$!
  sleep 2
  printf 'left-behind\n' >"$wk/session"
  printf '%s\n%s\n' "$stray" "$(mark "$stray")" >"$wk/pid"
  check "...or left behind" '[[ $(bash "$s/week.sh" stop) == *ENDED* ]] && sleep 9 && ! survived'
fi

echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
