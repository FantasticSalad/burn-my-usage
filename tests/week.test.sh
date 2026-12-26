#!/usr/bin/env bash
# BURN THE WEEK: the phrase and its confirmation (burn-week.sh), the watcher that keeps runs going
# (week.sh) through dropped sessions, stopping it, and what a run can't do to either. The limits are
# in week-limits.test.sh and the money in week-money.test.sh.
#   bash tests/week.test.sh
set -u
. "$(dirname "$0")/fixtures/week-lib.sh"

# --- the phrase --------------------------------------------------------------------------------
for text in "carry on" "what does BURN THE WEEK do?" "burn the week" "BURN THE WEEK please" "YES"; do
  check "\"$text\" does nothing" '[ -z "$(prompt s1 "$text")" ] && [ ! -e "$wk" ]'
done
out=$(prompt s1 "YES BURN THE WEEK")
check "the confirmation alone starts nothing" '[[ $out == *"not started"* && $out == *"Type BURN THE WEEK first"* ]] && [ ! -e "$wk/on" ]'
out=$(prompt s1 "  BURN THE WEEK! ")
check "the phrase brings the warning" '[[ $out == *systemMessage* && $out == *"no Claude left for your own work"* && $out == *"paid extra usage"* && $out == *"stay on and awake"* ]]'
check "Claude is told to show the warning and start nothing" '[[ $out == *additionalContext* && $out == *"Nothing has started"* ]]'
check "both messages are valid JSON" '! command -v node >/dev/null || printf %s "$out" | node -e "let s=\"\";process.stdin.on(\"data\",d=>s+=d).on(\"end\",()=>JSON.parse(s))"'
check "it says nothing is published, and names no landing script" '[[ $out == *"no publishing."* && $out != *"landing script"* ]]'
cp "$home/config.md" "$home/config.off"
printf -- '\n- land_script: /opt/land.sh\n' >>"$home/config.md"
out=$(prompt s1 "BURN THE WEEK")
check "with one, both messages say what is pushed" '[ "$(printf %s "$out" | grep -o "They do push merges you approve, with your landing script" | wc -l)" -eq 2 ]'
mv "$home/config.off" "$home/config.md"
check "nothing is on yet" '[ ! -e "$wk/on" ]'
out=$(prompt s2 "YES BURN THE WEEK")
check "another session's confirmation doesn't count" '[[ $out == *"not started"* ]] && [ ! -e "$wk/on" ]'
echo $(($(date +%s) - 700)) >"$wk/asked/s1"
out=$(prompt s1 "YES BURN THE WEEK")
check "nor does one more than ten minutes later" '[[ $out == *"not started"* ]] && [ ! -e "$wk/on" ]'
mv "$home/config.md" "$home/config.off"
check "without setup it says so" '[[ $(prompt s1 "BURN THE WEEK") == *"setup first"* ]]'
mv "$home/config.off" "$home/config.md"

# --- the whole of it: warned, confirmed, two runs, nothing left ---------------------------------
scene 'opening; limits 0.1 0.4; begin; reply; end more' 'opening; limits 0.2 0.5; begin; reply; end'
prompt s1 "BURN THE WEEK" >/dev/null
out=$(CLAUDECODE=1 CLAUDE_CODE_SESSION_ID=typed-in prompt s1 "YES, BURN THE WEEK")
check "the confirmation starts it" '[[ $out == *"BURN THE WEEK is on"* ]]'
wait_for 150 '[ -s "$wk/ended" ]'
check "a run that leaves work is followed by another" '[ "$(count)" = 2 ]'
check "a run with nothing left ends it" '[[ $(ended) == *"nothing left to do, with 50% of the week used"* ]]'
check "the first session gets its own id, auto mode and the burn home" 'grep -q -- "/burn-my-usage:burn-my-usage run --session-id [0-9a-f-]\{36\} --permission-mode auto --add-dir .*home" "$tmp/play/args.1"'
check "each run is a new session" '[ "$(sid_of 1)" != "$(sid_of 2)" ]'
check "a session doesn't pass for a command of the one it was typed in" 'grep -qx "unset unset" "$tmp/play/env.1"'
check "the run knows what it's part of" 'grep -q "^WEEK=on" "$tmp/play/start.1"'
check "its stop line is 100%" 'grep -q "^BURN_IT_ALL=on" "$tmp/play/start.1"'
check "nothing is left switched on" '[ ! -e "$wk/on" ] && [ -z "$(ls "$home/burn-it-all")" ]'
check "status says how it ended" '[[ $(bash "$s/week.sh" status) == *WEEK=off*"nothing left to do"* ]]'

# --- a session that drops ----------------------------------------------------------------------
scene 'opening; limits 0.1 0.4; begin; reply; exit 1' 'opening; limits 0.1 0.4; usage; reply; end'
watch
check "a dropped session is carried on, not started again" '[ "$(count)" = 2 ] && grep -q -- "--resume $(sid_of 1)" "$tmp/play/args.2"'
check "...with its 100% stop line" 'grep -qx "stop_at=100" "$tmp/play/usage"'
check "...and finishes" '[[ $(ended) == *"nothing left to do"* ]]'
scene 'opening; limits 0.1 0.4; begin; reply; exit 1'
watch
check "three in a row that drop early end it" '[ "$(count)" = 3 ] && [[ $(ended) == *"three sessions in a row dropped"* ]]'
check "...and it says how to finish the run" '[[ $(ended) == *"claude --resume "* ]]'
sid=$(sed -n 1p "$wk/session")
check "...whose stop line is the user's own again" '[ ! -e "$home/burn-it-all/$sid" ]'
out=$(prompt s1 "BURN THE WEEK")
check "the phrase is taken again when the run left over is the watcher's own" '[[ $out == *"Read this first"* ]]'
printf '%s\n' 'opening; limits 0.1 0.4; reply; end' >"$tmp/play/1"
watch
check "...which it carries on" 'grep -q -- "--resume $sid" "$tmp/play/args.4" && [[ $(ended) == *"nothing left to do"* ]]'
scene 'opening; limits 0.1 0.4; begin; reply; exit 1'
watch
prompt "$(sed -n 1p "$wk/session")" "finish the burn run" >/dev/null
check "once the user goes back to that run, it's theirs" '[[ $(prompt s1 "BURN THE WEEK") == *"A burn run is active"* ]]'
scene 'opening; limits 0.1 0.4; begin; reply; exit 1'
watch
sleep 60 &
other=$!
printf '%s\n%s\n' "$other" "some other time" >"$wk/pid"
prompt "$(sed -n 1p "$wk/session")" "finish the burn run" >/dev/null
check "...though another program has its number after a restart" '[[ $(prompt s1 "BURN THE WEEK") == *"A burn run is active"* ]]'
printf '%s\n' "$(sid_of 1)" >"$wk/session"
printf '%s\n%s\n' "$other" "$(mark "$other")" >"$wk/pid"
prompt "$(sid_of 1)" "/burn-my-usage:burn-my-usage run" >/dev/null
check "a message in a session that is the watcher's own changes nothing" '[ -s "$wk/session" ]'
printf '%s\n' "$other" >"$wk/pid"
prompt "$(sid_of 1)" "/burn-my-usage:burn-my-usage run" >/dev/null
check "...nor does the first, before it is marked" '[ -s "$wk/session" ]'
kill "$other"
scene 'opening; limits 0.1 0.4; begin; reply; limits 1 0.4 rejected five_hour $((now + 6)); exit 1'
launch
wait_for 60 'grep -q "5-hour limit" "$wk/log" 2>/dev/null'
prompt "$(sid_of 1)" "carry on" >/dev/null
wait_for 60 'grep -q "waiting: another burn run" "$wk/log"'
check "...even while the watcher waits to carry it on" '[ "$(count)" = 1 ] && grep -q "waiting: another burn run" "$wk/log" && [ ! -e "$home/burn-it-all/$(sid_of 1)" ]'
bash "$s/week.sh" stop >/dev/null
gone
scene 'opening; limits 0.99 0.4; begin; reply; end more' 'echo "Not logged in" >&2; exit 1'
watch
check "three that never start a run end it, with the reason" '[ "$(count)" -le 4 ] && [[ $(ended) == *"couldn'"'"'t start a run. Not logged in"* ]]'
scene 'opening; limits 0.1 0.4; begin; reply; end more'
watch
check "so do three that say there's more and do next to nothing" '[ "$(count)" = 3 ] && [[ $(ended) == *"three runs in a row"* ]]'
scene 'opening; limits 0.1 0.4; begin; reply; end more'
BMU_WEEK_MOST=4 BMU_WEEK_SHORT=0 watch
check "sessions that lasted don't count towards the three, but there is a most it will start" '[ "$(count)" = 4 ] && [[ $(ended) == *"more than a week needs"* ]]'

# --- a watcher that dies -----------------------------------------------------------------------
scene 'opening; limits 0.1 0.4; begin; work 40'
launch
wait_for 60 '[ -s "$tmp/play/alive.1" ]'
kill -9 "$watcher"
wait "$watcher" 2>/dev/null
sleep 5
last=$(cat "$tmp/play/alive.1")
sleep 3
check "a session doesn't outlive a watcher that was killed" '[ "$(cat "$tmp/play/alive.1")" = "$last" ] && ! survived'
check "status says it dropped" 'bash "$s/week.sh" status | grep -qx "WEEK=dropped"'
printf '%s\n' 'opening; limits 0.1 0.4; reply; end' >"$tmp/play/2"
check "the phrase is taken again" '[[ $(prompt s1 "BURN THE WEEK") == *"Read this first"* ]]'
watch
check "...and carries the same run on, once" '[ "$(count)" = 2 ] && grep -q -- "--resume $(sid_of 1)" "$tmp/play/args.2"'
scene 'opening; limits 0.1 0.4; begin; work 40'
launch
wait_for 60 '[ -s "$tmp/play/alive.1" ]'
kill "$watcher"
gone 20
check "a watcher told to end ends its session first" '! survived && [[ $(ended) == *"told to end"*"claude --resume"* ]]'
# Its second process looks every half a second here, and mustn't take the next session for its own.
scene 'opening; limits 0.1 0.4; begin; work 40'
launch
wait_for 60 '[ -s "$tmp/play/alive.1" ]'
kill -9 "$watcher"
wait "$watcher" 2>/dev/null
sleep 60 &
next=$!
printf '%s\n%s\n' "$next" "$(mark "$next")" >"$wk/pid"
sleep 5
check "what ends a killed watcher's session leaves the next one alone" 'kill -0 "$next"'
kill "$next"
end_strays
# The user deletes the folder, or all of Burn's home, to be rid of it. Nothing says which process it was
# any more, and the guard has lost its marker, so it has to end all the same.
for what in "$wk" "$home"; do
  scene 'opening; limits 0.1 0.4; begin; work 40'
  cp -R "$home" "$tmp/kept"
  launch
  wait_for 60 '[ -s "$tmp/play/alive.1" ]'
  rm -rf "$what"
  gone 30
  sleep 2
  last=$(cat "$tmp/play/alive.1")
  sleep 3
  check "a session ends when ${what##*/} is deleted" '[ "$(cat "$tmp/play/alive.1")" = "$last" ] && ! survived'
  end_strays
  rm -rf "$home" && mv "$tmp/kept" "$home"
done
# At the very moment it writes its id, too, before anyone has read it.
scene 'opening; limits 0.1 0.4; begin; work 20'
launch
wait_for 60 'ls "$wk"/pid-* >/dev/null 2>&1 && rm -rf "$wk"'
gone 30
sleep 4
check "a session whose folder goes as it starts never does" '[ "$(count)" = 0 ]'
end_strays 2>/dev/null
mkdir -p "$wk"
# ...and when the watcher is killed with its files gone.
scene 'opening; limits 0.1 0.4; begin; work 40'
launch
wait_for 60 '[ -s "$tmp/play/alive.1" ]'
rm -f "$wk"/pid*
kill -9 "$watcher"
wait "$watcher" 2>/dev/null
sleep 5
last=$(cat "$tmp/play/alive.1")
sleep 3
check "...or when its watcher is killed and no file says which it was" '[ "$(cat "$tmp/play/alive.1")" = "$last" ] && ! survived'
end_strays
# A watcher that was replaced ends its own session and not the one of the watcher that came after it.
scene 'opening; limits 0.1 0.4; begin; work 40'
launch
wait_for 60 '[ -s "$tmp/play/alive.1" ]'
sleep 60 &
next=$!
printf '%s\nanother-id\n' "$(date +%s)" >"$wk/on"
printf '%s\n%s\n' "$next" "$(mark "$next")" >"$wk/pid"
gone 30
last=$(cat "$tmp/play/alive.1")
sleep 3
check "a replaced watcher ends its own session" '[ "$(cat "$tmp/play/alive.1")" = "$last" ] && ! survived'
check "...and no other" 'kill -0 "$next" && [ "$(sed -n 1p "$wk/pid")" = "$next" ]'
kill "$next"
end_strays
# A session left going by a watcher and its second process both: as if everything but it was killed.
scene 'reply; work 90'
bash "$tmp/claude" -p x --session-id left-behind >/dev/null 2>&1 &
stray=$!
printf 'left-behind\n' >"$wk/session"
printf '%s\n%s\n' "$stray" "$(mark "$stray")" >"$wk/pid"
date +%s >"$wk/on"
check "a process has a start to know it by" '[ -n "$(mark "$stray")" ] && [ "$(mark "$stray")" = "$(sed -n 2p "$wk/pid")" ]'
check "status finds a session left behind" 'bash "$s/week.sh" status | grep -q "still going"'
out=$(bash "$s/week.sh" stop 2>&1)
check "stop ends it" '[[ $out == *ENDED* ]] || { echo "     | $out"; false; }'
check "...for good" 'wait_for 15 "! kill -0 $stray 2>/dev/null" || { echo "     | $(mark "$stray"), not $(sed -n 2p "$wk/pid")"; false; }'
wait "$stray" 2>/dev/null
sleep 90 &
other=$!
printf '%s\n%s\n' "$other" "some other time" >"$wk/pid"
bash "$s/week.sh" stop >/dev/null
check "but not another program that has its number now" 'kill -0 "$other"'
kill "$other"
# The program that reads the session's output dies, and the session doesn't. A grep of our own says
# which process it is, so no other is touched.
scene 'opening; limits 0.1 0.4; begin; work 30' 'opening; limits 0.1 0.4; cat "$PLAY/alive.1" >"$PLAY/then"; sleep 3; cat "$PLAY/alive.1" >"$PLAY/now"; reply; end'
mkdir -p "$tmp/bin"
printf '#!/usr/bin/env bash\n[ "$1" != --line-buffered ] || echo $$ >>"%s/reader"\nexec "%s" "$@"\n' "$tmp/play" "$(command -v grep)" >"$tmp/bin/grep"
chmod +x "$tmp/bin/grep"
PATH="$tmp/bin:$PATH" launch
wait_for 60 '[ -s "$tmp/play/alive.1" ]'
kill -9 "$(sed -n 1p "$tmp/play/reader")"
gone
check "a session whose output is lost is ended before it's carried on" '[ "$(count)" = 2 ] && [ "$(cat "$tmp/play/then")" = "$(cat "$tmp/play/now")" ]'

# --- stopping it -------------------------------------------------------------------------------
scene 'opening; limits 0.1 0.4; begin; until_over 15; end more'
launch
wait_for 60 '[ -s "$tmp/play/usage" ]'
bash "$s/week.sh" status >"$tmp/status"
bash "$s/week.sh" stop >/dev/null
gone
check "status says it's on" 'grep -qx "WEEK=on" "$tmp/status" && grep -q "^WEEK_ENDS=" "$tmp/status"'
check "stop lets the run finish the item in hand" 'grep -q "you stopped it" "$tmp/play/usage"'
check "...and nothing starts after it" '[ "$(count)" = 1 ] && [[ $(ended) == *"you stopped it"* ]]'
scene 'opening; limits 0.1 0.4; begin; work 20; end more'
launch
wait_for 60 '[ -s "$tmp/play/alive.1" ]'
bash "$s/week.sh" stop --now >/dev/null
gone
check "stop --now ends the session at once" '! survived && [[ $(ended) == *"you stopped it"*"claude --resume"* ]]'
scene 'opening; limits 0.1 0.4; begin; reply; limits 1 0.4 rejected five_hour $((now + 8)); exit 1'
launch
wait_for 60 'grep -q "5-hour limit" "$wk/log" 2>/dev/null'
bash "$s/week.sh" stop >/dev/null
gone
check "stop while it waits for a limit starts nothing after it" '[ "$(count)" = 1 ] && [[ $(ended) == *"you stopped it"*"claude --resume"* ]]'

# --- beside the user's own runs -----------------------------------------------------------------
scene 'opening; limits 0.1 0.4; begin; reply; end'
mkdir -p "$home/run.lock"
printf 'claude-code\nmine\nmine\n' >"$home/run.lock/owner"
check "the phrase is refused while a run is active" '[[ $(prompt s1 "BURN THE WEEK") == *"A burn run is active"* ]]'
launch
wait_for 60 'grep -q waiting "$wk/log" 2>/dev/null'
rm -rf "$home/run.lock"
gone
check "the watcher waits for the user's own run" 'grep -q "waiting: another burn run" "$wk/log" && [ "$(count)" = 1 ]'
scene 'opening; limits 0.1 0.4; begin; reply; work 20; end more'
launch
wait_for 60 '[ -s "$tmp/play/alive.1" ]'
check "it can't be started twice" '[[ $(prompt s1 "BURN THE WEEK") == *"on already"* ]]'
printf '%s\nanother-id\n' "$(date +%s)" >"$wk/on"
gone
check "a watcher that has been replaced leaves without a word" '[ "$(count)" = 1 ] && ! survived && [ ! -e "$wk/ended" ] && [ "$(sed -n 2p "$wk/on")" = another-id ]'
check "only the hook's id starts a watcher" '! bash "$s/week.sh" watch made-up 2>/dev/null'

# --- what a run can't do -----------------------------------------------------------------------
scene ''
now=$(date +%s)
printf '{"captured_at":%s,"rate_limits":{"seven_day":{"used_percentage":5,"resets_at":%s}}}\n' "$now" "$((now + 86400))" >"$home/usage.json"
bash "$s/start.sh" sess-a >/dev/null
for c in "bash \"$s/week.sh\" stop" "bash \"$s/week.sh\" watch x" "bash \"$s/week.sh\" \$x" "bash \"$s/week.sh\" \\stop" "bash \"$s/week.sh\" st''op" \
  "printf x | bash \"$s/burn-week.sh\"" "claude -p 'BURN THE WEEK'" "claude -p yes,\\ burn\\ the\\ week" "echo BURN THE WEEK | claude -p" \
  "cd /tmp; FOO=1 claude -p 'burn the week'" "timeout 60 /usr/bin/claude -p 'BURN THE WEEK'" "touch $home/week/on" "echo x > \"$home/week/on\"" "rm -rf $home/week" "cd $home && rm week/on" "cd $home && echo soon > week/stop"; do
  check "a run can't: ${c##*/}" '[[ $(guard sess-a Bash command "$c") == *deny* ]]'
done
check "nor from PowerShell" '[[ $(guard sess-a PowerShell command "Remove-Item ${home//\//\\}\\week\\on") == *deny* ]]'
check "a run can't write the watcher's files" '[[ $(guard sess-a Write file_path "$wk/on") == *deny* ]]'
for c in "bash \"$s/week.sh\" status" "cat $home/week/log" "git log --since='1 week ago'" "echo this week.sh is fine" \
  "grep -rn 'BURN THE WEEK' README.md" "grep -rn 'Claude Code: BURN THE WEEK' docs" "mkdir -p $tmp/code/calendar/week/events" \
  "git -C $tmp/code mv app/week/session app/session" "python3 -m pytest tests/week/session -q"; do
  check "a run can: ${c##*/}" '[ -z "$(guard sess-a Bash command "$c")" ]'
done
for text in "BURN THE WEEK" "yes burn the week" "BURN IT ALL" 'YES \u0042URN THE WEEK'; do
  out=$(printf '{"session_id":"sess-a","hook_event_name":"PreToolUse","cwd":"%s","tool_name":"ScheduleWakeup","tool_input":{"delaySeconds":60,"prompt":"%s","reason":"x"}}' "$(escape "$tmp")" "$text" | bash "$s/guard.sh")
  check "a run can't have it typed later: $text" '[[ $out == *"only the user types"* ]]'
done
out=$(printf '{"session_id":"sess-a","hook_event_name":"PreToolUse","cwd":"%s","tool_name":"ScheduleWakeup","tool_input":{"delaySeconds":60,"prompt":"look at C:\\\\users\\\\u0042 and the burn log again","reason":"x"}}' "$(escape "$tmp")" | bash "$s/guard.sh")
check "another wake-up is fine" '[ -z "$out" ]'
check "a run can name it in a commit" '[[ $(guard sess-a Bash command "git commit -m \"Docs: explain BURN THE WEEK\"") != *"only the user"* ]]'
bash "$s/stop.sh" sess-a >/dev/null

echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
