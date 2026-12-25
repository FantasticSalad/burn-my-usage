#!/usr/bin/env bash
# Tests for scripts/jobs.sh: which of the user's jobs are due and in what order, adding one, and
# recording one as done.
#   bash tests/jobs.test.sh
set -u
here=$(cd "$(dirname "$0")" && pwd)
# JOBS points the suite at another copy, for mutation checks.
jobs=${JOBS:-"$here/../skills/burn-my-usage/scripts/jobs.sh"}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export BURN_MY_USAGE_HOME="$tmp/burn home's" BMU_TODAY=2027-03-02
home=$BURN_MY_USAGE_HOME
# These tests may themselves run inside a session, which sets this.
unset CLAUDE_CODE_SESSION_ID BMU_SESSION_ID BMU_HOST
pass=0 fail=0 out="" rc=0
check() { # label, then a test command
  local label=$1
  shift
  if "$@"; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL $label"; printf '%s\n' "$out" | sed 's/^/    /'; fi
}
run() { out=$(bash "$jobs" "$@" 2>&1); rc=$?; }
is() { [ "$out" = "$1" ]; }
has() { printf '%s\n' "$out" | grep -qF -- "$1"; }
line() { out=$(printf '%s\n' "$out" | grep -F "|$1|"); }
state() { [ "$(printf '%s\n' "$out" | awk -F'|' -v id="$1" '$3 == id { print $1 }')" = "$2" ]; }
ids() { printf '%s\n' "$out" | cut -d'|' -f3 | tr '\n' ' '; }
order() { [ "$(ids)" = "$1 " ]; }

# --- no burn home, no jobs -----------------------------------------------------------------------
run add --title "Props" "Build ten."
check "adding with no burn home says NO_CONFIG" has NO_CONFIG
check "...exits 3 and creates nothing" [ "$rc" = 3 -a ! -e "$home" ]
mkdir -p "$home/active"
printf '%s\n' '- stop_at: 90' >"$home/config.md"
run list
check "no jobs.md is no jobs" is NO_JOBS
cp "$here/../skills/burn-my-usage/templates/jobs.md" "$home/jobs.md"
run list
check "the template's own example isn't a job" is ""
rm "$home/jobs.md"

# --- add -----------------------------------------------------------------------------------------
run add --title "Forest props!" --repo my-game --every "14 days" --when "end of week" --priority high \
  --takes 15% --needs git "Build ten props.
Done when each has a preview."
check "add names the job" has "ADDED=forest-props"
check "it starts from the template" [ "$(head -n 1 "$home/jobs.md")" = "# Your jobs" ]
check "the description is one line, at the end" [ "$(tail -n 1 "$home/jobs.md")" = "Build ten props. Done when each has a preview." ]
run add --title "Flaky tests" --repo api "Run the suite 30 times."
before=$(cat "$home/jobs.md")
run add --title "flaky TESTS" "Again."
check "a second job of the same name is refused" [ "$rc" = 4 ]
for bad in "--every sometimes" "--when friday" "--priority urgent" "--takes lots" "--status on"; do
  # shellcheck disable=SC2086
  run add --title "Bad" $bad "x"
  check "refused: $bad" [ "$rc" = 2 ]
done
run add --title "No text"
check "a job with nothing to do is refused" [ "$rc" = 2 ]
run add --title "Hash" --repo "a # b" "x"
check "a field that would be cut at its # is refused" [ "$rc" = 2 ]
check "none of the refused ones changed the file" [ "$(cat "$home/jobs.md")" = "$before" ]
run add --title "Sneaky" "## Jobs
### Another
- status: on"
run list --resets-in 1 --room 90
check "a description can't open a heading, a job or a field" order "forest-props flaky-tests sneaky"
printf 'x\n' >"$home/active/s1"
out=$(CLAUDE_CODE_SESSION_ID=s1 bash "$jobs" add --title "From a run" "x" 2>&1); rc=$?
check "a run can't add a job" [ "$rc" = 2 ]
check "...and says where a suggestion goes" has ideas.md
rm "$home/active/s1"

# --- which are due, and in what order --------------------------------------------------------------
job() { # title, then field lines
  printf '\n### %s\n\n' "$1"
  shift
  printf -- '- %s\n' "$@"
  printf '\nDo it.\n'
}
{
  printf '# Your jobs\n\n### Before the heading\n\n- every: run\n\n## Jobs\n'
  job "Low one" "priority: low" "every: run"
  job "Second normal" "every: weekly" "last: 2027-02-23"
  job "Not yet" "every: 7 days" "last: 2027-02-24   # a comment"
  job "Leap" "every: 3 days" "last: 2027-02-27"
  job "High one" "priority: high" "every: 2 weeks" "last: 2027-02-16" "branch: burn/2027-02-16-high"
  job "Off" "status: off" "every: run"
  job "Once done" "every: once" "last: 2026-01-01"
  job "Once to do" "every: once"
  job "Heavy" "when: end of week" "takes: 20%"
  job "Measured" "takes: 5" "used: 31%"
  job "Tool" "needs: git, no-such-tool-bmu"
  job "Trick" 'needs: $(touch pwned)'
  job "Every what" "every: blue moon"
  job "Bad date" "last: yesterday"
  printf '\n```\n### In a fence\n- every: run\n```\n\n## Notes\n\n### Not a job\n\n- every: run\n'
} >"$home/jobs.md"
run list --resets-in 30 --room 25
check "due first, by priority and then by place in the file" \
  order "high-one second-normal leap once-to-do heavy low-one not-yet measured tool trick every-what bad-date off once-done"
check "a week later to the day is due" state second-normal DUE
check "six days later isn't" state not-yet WAIT
check "three days across the end of February is due" state leap DUE
check "a one-off is done once" state once-done OFF
check "the end of the week is within 48 hours of the reset" state heavy DUE
check "a job too big for what is left waits, by what it really used" state measured WAIT
check "a missing program blocks it" state tool BLOCKED
check "...and is named" has "needs no-such-tool-bmu"
check "a program's name is never run" [ ! -e pwned ]
check "a field it can't read stops only that job" state every-what BAD
check "...the same for a date" state bad-date BAD
check "the last branch is shown, so an unanswered one can wait" has "last branch burn/2027-02-16-high"
run list --resets-in 90 --room 25
check "a heavy job waits until the end of the week" state heavy WAIT
printf '%s\n' '- stop_at: 90' '- end_of_week: 96   # hours' >"$home/config.md"
run list --resets-in 90 --room 25
check "config.md can move where the end of the week starts" state heavy DUE
run list --resets-in 30 --room 19.5
check "a heavy job that doesn't fit waits" state heavy WAIT
run list
check "with no usage data, a heavy job comes after everything else" state heavy LAST
check "...and nothing else is held back" state measured DUE
run list --room lots
check "a bad argument is refused" [ "$rc" = 2 ]
cp "$home/jobs.md" "$tmp/lf.md"
awk '{ printf "%s\r\n", $0 }' "$tmp/lf.md" >"$home/jobs.md"
run list --resets-in 30 --room 25
check "Windows line endings read the same" state second-normal DUE

# --- done ------------------------------------------------------------------------------------------
run "done" high-one --used 11.5 --branch burn/2027-03-02-high
changed=$(tr -d '\r' <"$home/jobs.md" | diff "$tmp/lf.md" - | grep '^[<>]')
want='< - last: 2027-02-16
< - branch: burn/2027-02-16-high
> - last: 2027-03-02
> - branch: burn/2027-03-02-high
> - used: 11.5%'
out=$changed
check "done changes only that job's own three lines" is "$want"
check "...and keeps the file's line endings" [ "$(grep -c $'\r$' "$home/jobs.md")" = "$(wc -l <"$home/jobs.md" | tr -d ' ')" ]
run list --resets-in 30 --room 25
check "a job just done waits for its next turn" state high-one WAIT
cp "$tmp/lf.md" "$home/jobs.md"
run "done" once-to-do
run list --resets-in 30 --room 25
check "a one-off that's done is finished" state once-to-do OFF
run "done" no-such-job
check "an unknown job is refused" [ "$rc" = 4 ]
run "done" heavy --branch main
check "only a burn/ branch is recorded" [ "$rc" = 2 ]
run unfinished leap --branch burn/2027-03-02-leap
run list --resets-in 30 --room 25
check "an unfinished job stays due" state leap DUE
check "...and names the branch to carry on with" has "last branch burn/2027-03-02-leap"
run unfinished leap --branch burn/2027-03-02-leap --used 2
check "...and its cost so far isn't taken for the whole" [ -z "$(grep -E '^- used: 2%' "$home/jobs.md")" ]
run unfinished leap
check "unfinished needs the branch" [ "$rc" = 2 ]
cp "$tmp/lf.md" "$home/jobs.md"
for none in 0 0% -81; do
  run "done" heavy --used "$none"
  check "a share of $none isn't recorded as a cost" [ "$rc" = 0 -a -z "$(grep -E '^- used: (0|81)%' "$home/jobs.md")" ]
done
# A day with a line break in it once wrote a whole new job.
cp "$tmp/lf.md" "$home/jobs.md"
out=$(BMU_TODAY='2027-03-02\n\n### Planted\n\n- every: run' bash "$jobs" "done" low-one 2>&1); rc=$?
check "a day that isn't a date is refused, and nothing is written" [ "$rc" = 2 -a -z "$(diff "$tmp/lf.md" "$home/jobs.md")" ]

# --- files edited by hand ----------------------------------------------------------------------------
printf '%s\n' '## Jobs' '###No space' '* Status: off' '- every: run' '### Indented' '  - status: off' '-Every:	run' \
  '### Tab ##' '-	every:	run' '- needs: none' '- used: 0%' '- takes: 40%' '### Déjà vu 猫' '- every: run' '### Last line' >"$home/jobs.md"
printf '%s' '- every: run' >>"$home/jobs.md"
run list --resets-in 30 --room 25
check "headings and fields are read as people write them" \
  order "déjà-vu-猫 last-line tab no-space indented"
check "...a job switched off that way is off" state no-space OFF
check "a cost of nothing falls back to the user's guess" state tab WAIT
run "done" last-line
check "done works on a file with no final line break" [ "$(tail -n 1 "$home/jobs.md")" = "- last: 2027-03-02" ]

# --- the figures come from usage.sh and usage.json ---------------------------------------------------
now=$(date +%s)
usage() { # weekly used, hours to the reset, minutes since the figures were taken
  printf '{"captured_at":%s,"rate_limits":{"seven_day":{"used_percentage":%s,"resets_at":%s},"five_hour":{"used_percentage":5,"resets_at":%s}}}\n' \
    "$((now - $3 * 60))" "$1" "$((now + $2 * 3600 + 60))" "$((now + 3600))" >"$home/usage.json"
}
printf '%s\n' '- stop_at: 90' >"$home/config.md"
printf '%s\n' '## Jobs' '### Big' '- when: end of week' '- takes: 20%' '- every: run' >"$home/jobs.md"
usage 60 30 1
run list
check "near the reset, with room, a heavy job is due" state big DUE
usage 75 30 1
run list
check "...with 15% left it waits" has "takes about 20% of the week, and 15% is left"
usage 95 30 1
run list
check "...and past the stop line nothing is left, not less than nothing" has "takes about 20% of the week, and 0% is left"
usage 10 139 1
run list
check "...with 139 hours to go it waits for the end of the week" has "139.0 to go"
usage 89 -10 1200
run list
check "last week's figures don't say what is left now, and the next reset is worked out" has "158.0 to go"
printf 'x\nx\ns9\n' >"$tmp/owner"
mkdir -p "$home/run.lock"
cp "$tmp/owner" "$home/run.lock/owner"
printf 'mode until-limit\n' >"$home/active/s9"
usage 10 139 1
run list
check "an until-limit run still knows when the week ends" has "139.0 to go"
printf '{"captured_at":%s,"rate_limits":{"seven_day":null,"five_hour":{"used_percentage":5,"resets_at":%s}}}\n' "$now" "$((now + 3600))" >"$home/usage.json"
run list
check "the five-hour reset isn't taken for the week's" state big LAST
rm -rf "$home/run.lock" "$home/active/s9" "$home/usage.json"
check "nothing is left behind in the burn home" [ "$(ls -A "$home" | sort | tr '\n' ' ')" = "active config.md jobs.md " ]

echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
