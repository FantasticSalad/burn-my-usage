#!/usr/bin/env bash
# BURN THE WEEK's watcher and the limits: the 5-hour one, the weekly one, the week's reset, and the
# usage figures a run sees. week.test.sh has the rest.
#   bash tests/week-limits.test.sh
set -u
. "$(dirname "$0")/fixtures/week-lib.sh"

# --- the 5-hour limit --------------------------------------------------------------------------
scene 'opening; limits 0.9 0.4; begin; reply; limits 1 0.45 rejected five_hour $((now + 4)); exit 1' 'opening; limits 0.01 0.45; reply; end'
began=$(date +%s)
watch
check "the 5-hour limit is waited out" '[ "$(count)" = 2 ] && [ $(($(date +%s) - began)) -ge 4 ] && grep -q "5-hour limit is used up" "$wk/log"'
check "...and the same session carries on" 'grep -q -- "--resume" "$tmp/play/args.2" && [[ $(ended) == *"nothing left to do"* ]]'
scene 'opening; limits 0.9 0.4; begin; reply; end; limits 1 0.45 rejected five_hour $((now + 4)); exit 1'
watch
check "a run that had finished doesn't wait for the next window" '[ "$(count)" = 1 ] && [[ $(ended) == *"nothing left to do"* ]]'
scene 'opening; limits 0.9 0.4; begin; reply; end more; limits 1 0.45 rejected five_hour $((now + 4)); exit 1' 'opening; limits 0.01 0.45; begin; reply; end'
watch
check "...unless it left more to do" '[ "$(count)" = 2 ] && grep -q "5-hour limit is used up" "$wk/log" && ! grep -q -- "--resume" "$tmp/play/args.2"'
scene 'five_reset=$((now + 5)); opening; limits 0.5 0.4; begin; reply; limits 0.995 0.41; exit 1' 'opening; limits 0.01 0.41; reply; end'
watch
check "a full 5-hour window is waited out though nothing said refused" 'grep -q "5-hour limit is used up" "$wk/log" && [ "$(count)" = 2 ]'
scene 'five_reset=$((now + 4)); opening; limits 0.5 0.4; begin; reply; usage; sleep 6; usage; end'
watch
check "a run that works through the reset still has its figures" 'grep -q "verdict=go" "$tmp/play/usage" && ! grep -q five_hour "$tmp/play/usage"'

# --- the weekly limit --------------------------------------------------------------------------
scene 'opening; limits 0.5 0.97; begin; reply; limits 0.6 0.995; reply; end more'
watch
check "at 99% of the week it ends, with work left or not" '[ "$(count)" = 1 ] && [[ $(ended) == *"the weekly limit is used up (99.5%)"* ]]'
scene 'opening; limits 0.5 0.97; begin; reply; limits 0.6 1 rejected seven_day $((now + 4)); exit 1' 'week_reset=$((now + 604800)); opening; limits 0.01 0.01; usage; reply; end more'
watch
check "a run the weekly limit cut off gets one session after the reset, to wrap up" '[ "$(count)" = 2 ] && grep -q "Start nothing new" "$tmp/play/args.2" && grep -q "verdict=wrap" "$tmp/play/usage"'
check "...and nothing after it" '[[ $(ended) == *"the weekly limit is used up"* ]]'
scene 'opening; limits 0.5 0.97; begin; reply; limits 0.6 1 rejected seven_day $((now + 2)); exit 1' 'week_reset=$((now + 604800)); opening; limits 0.01 0.01; reply; limits 1 0.02 rejected five_hour $((now + 2)); exit 1'
watch
check "a wrap-up that meets limits of its own gets one more try and no other" '[ "$(count)" = 3 ] && [[ $(ended) == *"the weekly limit is used up"*"claude --resume"* ]]'
scene 'opening; limits 0.5 0.97; begin; reply; limits 0.6 1 rejected seven_day $((now + 2)); exit 1' 'week_reset=$((now + 604800)); opening; limits 0.01 0.01; work 40'
BMU_WEEK_WRAP=8 watch
check "one that goes on and on is ended after an hour" '[ "$(count)" = 2 ] && ! survived && [[ $(ended) == *"the weekly limit is used up"* ]]'

# --- the week resets while it works ------------------------------------------------------------
scene 'week_reset=$((now + 4)); opening; limits 0.1 0.4; begin; until_over 15; end more'
watch
check "when the week resets the run is told to wrap up" 'grep -q "verdict=wrap" "$tmp/play/usage" && grep -q "the weekly limit reset" "$tmp/play/usage"'
check "...and no other starts" '[ "$(count)" = 1 ] && [[ $(ended) == *"the weekly limit reset"* ]]'
scene 'opening; limits 0.1 0.4; begin; reply; week_reset=$((now + 604800)); limits 0.1 0.01; until_over 15; end more'
watch
check "so is one whose week was reset early" '[ "$(count)" = 1 ] && grep -q "the weekly limit reset" "$tmp/play/usage"'

# --- the figures a run sees ---------------------------------------------------------------------
scene 'opening; reply; sleep 0.5; limits 0.1 0.4; begin; reply; end'
BMU_WEEK_MINUTE=8 watch
check "the figures may come just after the first reply" '[[ $(ended) == *"nothing left to do"* ]]'
scene 'opening; reply; (sleep 2; limits 0.1 0.4) & begin; reply; end'
BMU_WEEK_MINUTE=8 watch
check "...and a run that starts before them waits for them" '[[ $(ended) == *"nothing left to do"* ]] && ! grep -q NO_USAGE "$tmp/play/start.1"'
scene 'opening; limits 0.123 0.4; begin; usage; reply; end'
watch
check "a session with no window has usage figures" 'grep -qx "weekly_used=40" "$tmp/play/usage" && grep -qx "five_hour_used=12.3" "$tmp/play/usage" && grep -q "verdict=go" "$tmp/play/usage"'
scene 'opening; limits 0.1 0.4; begin; sleep 3; reply; sleep 1; reply; sleep 2; cp "$BURN_MY_USAGE_HOME/usage.json" "$PLAY/later"; echo "$now" >"$PLAY/began"; end'
watch
check "they stay fresh while replies come" '[ "$(sed "s/.*captured_at\":\([0-9]*\).*/\1/" "$tmp/play/later")" -gt "$(cat "$tmp/play/began")" ]'
scene 'opening; limits 0.1 0.4; begin; reply; sleep 2; cat "$BURN_MY_USAGE_HOME/week/events" >"$PLAY/kept"; printf "%s\n%s\n" 1 1 >"$BURN_MY_USAGE_HOME/week/beat"; BMU_WEEK_ASKED=1 usage; end'
watch
check "nothing a session said is kept, even while it runs" 'grep -q "\"type\":\"assistant\"" "$tmp/play/kept" && ! grep -q working "$tmp/play/kept" && ! grep -rq working "$wk" "$home/usage.json"'
check "a run whose watcher has gone quiet is told its figures can't be trusted" 'grep -q "verdict=unknown" "$tmp/play/usage" && grep -q "watcher has stopped" "$tmp/play/usage"'

echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
