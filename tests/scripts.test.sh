#!/usr/bin/env bash
# Tests for the run scripts: usage-tap.sh, usage.sh, start.sh, stop.sh, repo-check.sh and wish.sh.
#   bash tests/scripts.test.sh
set -u
here=$(cd "$(dirname "$0")" && pwd)
s="$here/../skills/burn-my-usage/scripts"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export BURN_MY_USAGE_HOME="$tmp/home"
home=$BURN_MY_USAGE_HOME
# These tests may themselves run inside a Claude Code session, which sets this.
unset CLAUDE_CODE_SESSION_ID

pass=0
fail=0
expect() { # label, haystack, needle
  case "$2" in
    *"$3"*) pass=$((pass + 1)) ;;
    *)
      fail=$((fail + 1))
      printf 'FAIL %s\n  wanted: %s\n  got: %s\n' "$1" "$3" "$2"
      ;;
  esac
}
refute() { # label, haystack, needle
  case "$2" in
    *"$3"*)
      fail=$((fail + 1))
      printf 'FAIL %s\n  did not want: %s\n  got: %s\n' "$1" "$3" "$2"
      ;;
    *) pass=$((pass + 1)) ;;
  esac
}

now=$(date +%s)
week_reset=$((now + 50 * 3600))
five_reset=$((now + 90 * 60))
status_json() { # weekly used, five-hour used
  printf '{"model":{"display_name":"Opus"},"cwd":"/x","rate_limits":{"five_hour":{"used_percentage":%s,"resets_at":%s},"seven_day":{"used_percentage":%s,"resets_at":%s}},"cost":{"total_cost_usd":1.2}}' \
    "$2" "$five_reset" "$1" "$week_reset"
}

# --- usage.sh with no data ---------------------------------------------------------------------
out=$(bash "$s/usage.sh")
expect "no data is unknown" "$out" "verdict=unknown"

# --- usage-tap.sh --------------------------------------------------------------------------
out=$(status_json 41.2 23.5 | bash "$s/usage-tap.sh")
expect "tap prints the weekly figure" "$out" "7d 41%"
expect "tap prints the five-hour figure" "$out" "5h 24%"
saved=$(cat "$home/usage.json")
expect "tap saves rate_limits" "$saved" '"seven_day":{"used_percentage":41.2'
refute "tap keeps nothing else" "$saved" "total_cost_usd"
refute "tap keeps nothing else (cwd)" "$saved" '"cwd"'

# A reply with no rate_limits (start of a session, or an API-key session) keeps the old data.
printf '{"model":{"display_name":"Opus"}}' | bash "$s/usage-tap.sh" >/dev/null
expect "missing rate_limits leaves usage.json alone" "$(cat "$home/usage.json")" "41.2"

# Your own status line still runs, with the same input.
printf 'cat >/dev/null; echo my-own-line' >"$home/statusline-next"
out=$(status_json 41.2 23.5 | bash "$s/usage-tap.sh")
expect "tap hands over to the saved status line" "$out" "my-own-line"
rm "$home/statusline-next"

# --- usage.sh verdicts -------------------------------------------------------------------------
out=$(bash "$s/usage.sh")
expect "41% is go" "$out" "verdict=go"
expect "weekly figure reported" "$out" "weekly_used=41.2"
expect "reset reported" "$out" "weekly_resets_in_hours=50.0"
expect "five-hour reported" "$out" "five_hour_used=23.5"

status_json 86 10 | bash "$s/usage-tap.sh" >/dev/null
expect "86% is wrap at the default 90" "$(bash "$s/usage.sh")" "verdict=wrap"
status_json 90 10 | bash "$s/usage-tap.sh" >/dev/null
expect "90% is stop" "$(bash "$s/usage.sh")" "verdict=stop"
expect "--stop-at overrides" "$(bash "$s/usage.sh" --stop-at 98)" "verdict=go"

mkdir -p "$home"
printf '# Settings\n\n- stop_at: 70   # leave plenty for the weekend\n' >"$home/config.md"
status_json 60 10 | bash "$s/usage-tap.sh" >/dev/null
out=$(bash "$s/usage.sh")
expect "stop_at read from config.md" "$out" "stop_at=70"
expect "60% under a 70 line is go" "$out" "verdict=go"
status_json 66 10 | bash "$s/usage-tap.sh" >/dev/null
expect "66% under a 70 line is wrap" "$(bash "$s/usage.sh")" "verdict=wrap"
# A key left blank with only its comment, as the template ships some, reads as the default.
printf '# Settings\n\n- stop_at:          # blank: the default, 90\n' >"$home/config.md"
expect "a blank stop_at with a comment is the default" "$(bash "$s/usage.sh")" "stop_at=90"
rm "$home/config.md"

# Stale data: the status line stopped updating.
printf '{"captured_at":%s,"rate_limits":{"seven_day":{"used_percentage":10,"resets_at":%s}}}\n' $((now - 3 * 3600)) "$week_reset" >"$home/usage.json"
out=$(bash "$s/usage.sh")
expect "three-hour-old data is unknown" "$out" "verdict=unknown"
expect "stale reason given" "$out" "minutes old"

# The weekly window reset after the data was saved.
printf '{"captured_at":%s,"rate_limits":{"seven_day":{"used_percentage":95,"resets_at":%s}}}\n' "$now" $((now - 60)) >"$home/usage.json"
expect "a passed reset is unknown, not stop" "$(bash "$s/usage.sh")" "verdict=unknown"

# A gateway spend limit counts too.
printf '{"captured_at":%s,"rate_limits":{"seven_day":{"used_percentage":20,"resets_at":%s},"spend_limit":{"used_percentage":93,"resets_at":%s}}}\n' "$now" "$week_reset" "$week_reset" >"$home/usage.json"
expect "spend limit past the line is stop" "$(bash "$s/usage.sh")" "verdict=stop"

# --- start.sh and stop.sh -------------------------------------------------------------------
out=$(bash "$s/start.sh" "../evil" 2>&1)
expect "start rejects a bad session id" "$out" "ERROR"
# Without a config, start refuses and creates nothing.
rm -rf "$home/active" "$home/runs"
out=$(bash "$s/start.sh" sess-1 2>&1); rc=$?
expect "start without config is refused" "$out" "NO_CONFIG"
expect "start without config exits 3" "$rc" "3"
expect "start without config reports it" "$out" "HAS_config=no"
refute "start without config marks no session" "$(ls "$home")" "active"
refute "start without config makes no run folder" "$(ls "$home")" "runs"
printf 'synthetic config\n' >"$home/config.md"
# Without a usable roots.txt the guard refuses every repository edit, so a run would do
# nothing useful. Start refuses and creates nothing.
out=$(bash "$s/start.sh" sess-1 2>&1); rc=$?
expect "start without roots.txt is refused" "$out" "NO_ROOTS"
expect "start without roots.txt exits 3" "$rc" "3"
refute "start without roots.txt marks no session" "$(ls "$home")" "active"
refute "start without roots.txt takes no run lock" "$(ls "$home")" "run.lock"
printf '# comment only\n\nrelative/path\n' >"$home/roots.txt"
out=$(bash "$s/start.sh" sess-1 2>&1); rc=$?
expect "start with no absolute root is refused" "$out" "NO_ROOTS"
refute "start with no absolute root marks no session" "$(ls "$home")" "active"
printf '%s\n' "$tmp/code" >"$home/roots.txt"
# A landing script the guard couldn't go by would be left unguarded, so nothing starts on one.
printf '#!/usr/bin/env bash\n' >"$tmp/land.sh"
printf 'MZ' >"$tmp/land.exe"
for bad in land.sh '"/opt/land.sh"' /nowhere/land.sh "$tmp" "$tmp/land.exe" "$tmp/x/../land.sh" bash "$(command -v bash)"; do
  printf -- '- land_script:   # the blank line of the template\n- land_script: %s\n' "$bad" >"$home/config.md"
  out=$(bash "$s/start.sh" --until-limit sess-1 2>&1); rc=$?
  expect "start on land_script $bad is refused" "$out" "BAD_LAND_SCRIPT"
  expect "start on land_script $bad exits 3" "$rc" "3"
done
refute "start on a bad land_script marks no session" "$(ls "$home")" "active"
refute "start on a bad land_script takes no run lock" "$(ls "$home")" "run.lock"
# When a run may land branches, its marker holds each repository's git settings as they were. The guard
# compares them (land-script.test.sh). Single branches' settings change all the time and don't count.
mark_of() { # config.md's land_script line
  printf '%s\n' "$1" >"$home/config.md"
  bash "$s/start.sh" --until-limit sess-1 >/dev/null 2>&1
  grep '^repo ' "$home/active/sess-1"
  bash "$s/stop.sh" sess-1 >/dev/null 2>&1
}
for r in one group/two; do git -c init.defaultBranch=main init -q "$tmp/code/$r"; done
printf '# mine\n%s # code\r\n' "$tmp/code" >"$home/roots.txt"
m1=$(mark_of "land_script: $tmp/land.sh")
expect "the marker names a repository" "$m1" "code/one/.git"
expect "and one in a folder of its own" "$m1" "code/group/two/.git"
git -C "$tmp/code/one" config branch.burn/x.remote origin
git -C "$tmp/code/one" config lfs.x y
if [ "$(mark_of "land_script: $tmp/land.sh")" = "$m1" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL a branch's own settings changed the mark"; fi
git -C "$tmp/code/one" config url.a.insteadOf b
if [ "$(mark_of "land_script: $tmp/land.sh")" != "$m1" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL a new address didn't change the mark"; fi
# The guard's shell can have another language, which orders the hooks another way, and an old git that can't
# list settings with their scope has to make no mark rather than one that covers none.
printf 'a\n' >"$tmp/code/one/.git/hooks/B-hook"
printf 'b\n' >"$tmp/code/one/.git/hooks/a-hook"
one_mark() { (. "$s/lib.sh"; repo_mark "$tmp/code/one"); }
if [ "$(LC_ALL=C one_mark)" = "$(LC_ALL=en_US.UTF-8 one_mark 2>/dev/null)" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL the mark depends on the language"; fi
mkdir "$tmp/oldgit"
printf '#!/usr/bin/env bash\ncase " $* " in *" --show-scope "*) exit 129 ;; esac\nexec "%s" "$@"\n' "$(command -v git)" >"$tmp/oldgit/git"
chmod +x "$tmp/oldgit/git"
if out=$(PATH="$tmp/oldgit:$PATH" one_mark); then fail=$((fail + 1)); echo "FAIL a git without --show-scope made a mark: $out"; else pass=$((pass + 1)); fi
# .git can be a file: a repository kept elsewhere has a mark too, and one with a worktree beside it only one.
git -c init.defaultBranch=main init -q --separate-git-dir "$tmp/elsewhere.git" "$tmp/code/apart"
git -C "$tmp/code/one" -c user.name=t -c user.email=t@example.com commit -q --no-verify --allow-empty -m init
git -C "$tmp/code/one" worktree add -q "$tmp/code/one-too" -b too 2>/dev/null
m=$(mark_of "land_script: $tmp/land.sh")
expect "the marker names a repository kept elsewhere" "$m" "/elsewhere.git"
expect "and one with a worktree beside it once" "$(printf '%s\n' "$m" | grep -c 'code/one/.git$')" "1"
refute "without a landing script there is none" "x$(mark_of 'land_script:')" "repo "
rm -rf "$tmp/code/one" "$tmp/code/group" "$tmp/code/apart" "$tmp/code/one-too" "$tmp/elsewhere.git"
printf '%s\n' "$tmp/code" >"$home/roots.txt"
for good in "- land_script:   # blank" "land_script : \`$tmp/land.sh\`  # mine" "$(printf '\357\273\277')land_script: $tmp/land.sh"; do
  printf '%s\n' "$good" >"$home/config.md"
  out=$(bash "$s/start.sh" --until-limit sess-1 2>&1)
  expect "start with: $good" "$out" "RUN_DIR="
  case "$good" in
    *blank) refute "a blank land_script isn't reported" "$out" "LAND_SCRIPT=" ;;
    *) expect "start says which script it read" "$out" "LAND_SCRIPT=$tmp/land.sh" ;;
  esac
  bash "$s/stop.sh" sess-1 >/dev/null 2>&1
done
rm -rf "$home/active" "$home/runs"
printf 'synthetic config\n' >"$home/config.md"
# A run with usage checks needs a current usage figure. Without one, start refuses, says how to
# refresh it, and leaves nothing behind: no marker, run folder or lock.
weekly() { # captured at, percent used
  printf '{"captured_at":%s,"rate_limits":{"seven_day":{"used_percentage":%s,"resets_at":%s}}}\n' "$1" "$2" "$week_reset" >"$home/usage.json"
}
refused() { # label
  expect "$1: refused" "$out" "NO_USAGE"
  expect "$1: exits 3" "$rc" "3"
  refute "$1: no run dir reported" "$out" "RUN_DIR="
  refute "$1: marks no session" "$(ls "$home")" "active"
  refute "$1: makes no run folder" "$(ls "$home")" "runs"
  refute "$1: takes no run lock" "$(ls "$home")" "run.lock"
}
weekly $((now - 3 * 3600)) 10
for flag in "" --run; do
  out=$(bash "$s/start.sh" $flag sess-1 2>&1); rc=$?
  refused "start ${flag:-with no flag} on stale usage"
  expect "stale: says how old" "$out" "minutes old"
  expect "stale: says to open a terminal session" "$out" "terminal claude session"
done
rm "$home/usage.json"
out=$(bash "$s/start.sh" --run sess-1 2>&1); rc=$?
refused "start with no usage.json"
expect "missing: says to open a terminal session" "$out" "terminal claude session"
# A stop line that can't be read is the config's fault: refreshing usage wouldn't help.
weekly "$now" 10
printf -- '- stop_at: lots\n' >"$home/config.md"
out=$(bash "$s/start.sh" sess-1 2>&1); rc=$?
refused "start with a bad stop_at"
expect "bad stop_at: names it" "$out" "correct stop_at in config.md"
refute "bad stop_at: doesn't blame usage.json" "$out" "terminal claude session"
printf 'synthetic config\n' >"$home/config.md"
# An until-limit run never reads usage, so stale data doesn't stop it.
weekly $((now - 3 * 3600)) 10
out=$(bash "$s/start.sh" --until-limit sess-1 2>&1); rc=$?
expect "until-limit starts on stale usage" "$rc $out" "UNTIL_LIMIT=on"
expect "until-limit on stale usage marks the session" "$(ls "$home/active" 2>&1)" "sess-1"
# While another run is active, that is the answer, whatever the usage data says.
expect "another active run is reported before stale usage" "$(bash "$s/start.sh" --run sess-2 2>&1)" "OTHER_RUN_ACTIVE= sess-1"
bash "$s/stop.sh" sess-1 >/dev/null
rm -rf "$home/active" "$home/runs"
weekly "$now" 10
# Inbox page answers saved by an earlier run are stale; a run starts with none on disk.
mkdir -p "$home/page-answers/sess-1/answers"
printf '{}\n' >"$home/page-answers/sess-1/answers/br-old.json"
out=$(bash "$s/start.sh" sess-1)
refute "start clears old inbox page answers" "$(ls "$home")" "page-answers"
expect "start marks the session" "$(ls "$home/active")" "sess-1"
expect "start reports the run dir" "$out" "RUN_DIR="
expect "start reports the config" "$out" "HAS_config=yes"
refute "no other run yet" "$out" "OTHER_RUN_ACTIVE"
out=$(bash "$s/start.sh" sess-2)
expect "a second session sees the first run" "$out" "OTHER_RUN_ACTIVE= sess-1"
mkdir -p "$home/owned/sess-1"
printf 'synthetic worktree\n' >"$home/owned/sess-1/item"
expect "stop refuses unfinished owned work" "$(bash "$s/stop.sh" sess-1 2>&1)" WORK_REMAINS
expect "refused stop keeps guard marker" "$(ls "$home/active")" sess-1
rm "$home/owned/sess-1/item"
out=$(bash "$s/stop.sh" sess-1)
expect "stop removes the marker" "$out" "STOPPED"
refute "marker gone" "$(ls "$home/active")" "sess-1"
expect "stop is idempotent" "$(bash "$s/stop.sh" sess-1)" "NOT_ACTIVE"
bash "$s/stop.sh" sess-2 >/dev/null

# With no id passed (an older Claude Code that doesn't substitute ${CLAUDE_SESSION_ID}), the
# environment's session id is used; if both are present and differ, both are marked.
expect "no id and no env is an error" "$(bash "$s/start.sh" 2>&1)" "ERROR"
out=$(CLAUDE_CODE_SESSION_ID=env-sess bash "$s/start.sh")
expect "falls back to CLAUDE_CODE_SESSION_ID" "$(ls "$home/active")" "env-sess"
CLAUDE_CODE_SESSION_ID=env-sess bash "$s/stop.sh" >/dev/null
out=$(CLAUDE_CODE_SESSION_ID=env-sess bash "$s/start.sh" arg-sess)
expect "different ids: both marked (arg)" "$(ls "$home/active")" "arg-sess"
expect "different ids: both marked (env)" "$(ls "$home/active")" "env-sess"
expect "different ids are reported" "$out" "SESSION_IDS_DIFFER"
# Marking the calling session turns the guard on there too, which surprises a user who passed
# a test id. Name both and say how to end it.
expect "the report names the id passed" "$out" "passed arg-sess"
expect "the report names this session's id" "$out" "this session env-sess"
expect "the report says the guard is on here" "$out" "guard is on in this session"
expect "a bad id is an error even with env set" "$(CLAUDE_CODE_SESSION_ID=env-sess bash "$s/start.sh" '../x' 2>&1)" "ERROR"
out=$(CLAUDE_CODE_SESSION_ID=env-sess bash "$s/stop.sh" arg-sess)
expect "stop clears both" "$out" "STOPPED"
refute "both markers gone" "$(ls "$home/active")" "sess"

# --paths changes nothing.
rm -rf "$home/runs"
out=$(bash "$s/start.sh" --paths)
expect "--paths prints the home" "$out" "BURN_HOME="
# "0.2.5" alone doesn't say which code ran when main and the marketplace differ: print the
# version, and the commit when the scripts run from a git checkout (as here).
version=$(sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$here/../.claude-plugin/plugin.json" | head -n 1)
expect "--paths prints the plugin version" "$out" "VERSION=$version"
repo_dir="$here/.."
command -v cygpath >/dev/null 2>&1 && repo_dir=$(cygpath -m "$repo_dir")
head_sha=$(git -C "$repo_dir" rev-parse --short HEAD)
expect "the test can read this checkout's commit" "$head_sha" "$(printf '%s' "$head_sha" | grep -E '^[0-9a-f]{7,}$')"
refute "the test's commit is not empty" "x${head_sha}x" "xx"
expect "--paths prints the commit in a checkout" "$out" "COMMIT=$head_sha"
# Git Bash on Windows can print a wrong zone label (AUSEST for AEDT), so the offset is shown.
lt=$(printf '%s\n' "$out" | sed -n 's/^LOCAL_TIME=//p')
case "$lt" in
  *"(UTC+"[0-9][0-9][0-9][0-9]")" | *"(UTC-"[0-9][0-9][0-9][0-9]")") pass=$((pass + 1)) ;;
  *) fail=$((fail + 1)); printf 'FAIL LOCAL_TIME shows the UTC offset\n  got: %s\n' "$lt" ;;
esac
refute "--paths makes no run folder" "$(ls "$home")" "runs"

# --- repo-check.sh ------------------------------------------------------------------------------
g() { git -c user.name=t -c user.email=t@example.com -c init.defaultBranch=main "$@"; }
code="$tmp/code dir"
mkdir -p "$code/origin.git" "$code/org/app" "$code/lib"
g init -q --bare "$code/origin.git"
g -C "$code/org/app" init -q
printf 'x\n' >"$code/org/app/a.txt"
g -C "$code/org/app" add a.txt
g -C "$code/org/app" commit -q -m one
g -C "$code/org/app" remote add origin "$code/origin.git"
g -C "$code/org/app" push -q origin main
g -C "$code/org/app" remote set-head origin main
g -C "$code/org/app" switch -q -c burn/2026-10-08-fix
printf 'y\n' >>"$code/org/app/a.txt"
g -C "$code/org/app" commit -q -am fix
g -C "$code/org/app" switch -q main
printf 'dirty\n' >"$code/org/app/b.txt"
g -C "$code/lib" init -q
printf 'x\n' >"$code/lib/a.txt"
g -C "$code/lib" add a.txt
g -C "$code/lib" commit -q -m one

out=$(bash "$s/repo-check.sh" "$code")
expect "finds a repo two levels down, in a folder with a space" "$out" "org/app"
expect "finds a repo one level down" "$out" "lib "
expect "flags uncommitted work" "$out" "DIRTY"
expect "flags no remote" "$out" "NO-REMOTE"
expect "lists the burn branch" "$out" "org/app: burn/2026-10-08-fix (1 commits on main, local only"
refute "a bare repo is not listed" "$out" "origin.git "
expect "the full scan lists worktrees" "$out" "worktree "

# --summary is for setup: the table and one line per repo with open work, nothing raw.
g -C "$code/org/app" worktree add -q "$tmp/app-wt" -b side
out=$(bash "$s/repo-check.sh" --no-fetch --summary "$code")
expect "summary keeps the table" "$out" "org/app"
expect "summary keeps the notes" "$out" "DIRTY"
refute "summary has no raw worktree list" "$out" "worktree "
refute "summary has no remote branch list" "$out" "Remote: "
expect "summary counts open branches and worktrees" "$out" "org/app: 1 unmerged branch, 1 other worktree"
refute "summary skips a repo with nothing open" "$out" "lib: "
expect "summary explains IDLE" "$out" "IDLE"
out=$(bash "$s/repo-check.sh" --summary --no-fetch "$code")
expect "flags work in either order" "$out" "org/app: 1 unmerged branch"

# wish.sh: "wishlist X" adds one line to the wishlist, and does nothing else.
wh="$tmp/wish home's"
out=$(BURN_MY_USAGE_HOME="$wh" bash "$s/wish.sh" "api: add tests" 2>&1); rc=$?
expect "a wish with no burn home says NO_CONFIG" "$out" "NO_CONFIG"
expect "a wish with no burn home exits 3" "$rc" "3"
[ -e "$wh" ] && r=created || r=absent
expect "a wish with no burn home creates nothing" "$r" "absent"
mkdir -p "$wh"
printf 'synthetic config\n' >"$wh/config.md"
out=$(BURN_MY_USAGE_HOME="$wh" bash "$s/wish.sh" "api: add tests for the rate limiter. Done when a test fails on main." 2>&1)
expect "a wish reports the line" "$out" "ADDED=- [ ] api: add tests for the rate limiter. Done when a test fails on main."
expect "a missing wishlist starts from the template" "$(head -n 1 "$wh/wishlist.md")" "# Wishlist"
expect "the wish is the last line, after the Items heading" "$(sed -n '/^## Items/,$p' "$wh/wishlist.md" | tail -n 1)" "- [ ] api: add tests for the rate limiter. Done when a test fails on main."
out=$(BURN_MY_USAGE_HOME="$wh" bash "$s/wish.sh" "- [x] webapp:  CSV export
breaks on	commas " 2>&1)
expect "line breaks, tabs and a written checkbox are tidied into one unticked line" "$(tail -n 1 "$wh/wishlist.md")" "- [ ] webapp: CSV export breaks on commas"
expect "the first wish is still there, once" "$(grep -c 'Done when a test fails on main' "$wh/wishlist.md")" "1"
printf '# Wishlist\n\n## Items\n\n- [ ] cli: no newline at the end' >"$wh/wishlist.md"
BURN_MY_USAGE_HOME="$wh" bash "$s/wish.sh" "cli: --json for list" >/dev/null 2>&1
expect "a wish after a last line with no line break starts its own line" "$(tail -n 2 "$wh/wishlist.md" | head -n 1)" "- [ ] cli: no newline at the end"
expect "and is the new last line" "$(tail -n 1 "$wh/wishlist.md")" "- [ ] cli: --json for list"
out=$(BURN_MY_USAGE_HOME="$wh" bash "$s/wish.sh" "  " 2>&1); rc=$?
expect "an empty wish exits 2" "$rc" "2"
expect "an empty wish adds nothing" "$(tail -n 1 "$wh/wishlist.md")" "- [ ] cli: --json for list"
[ -e "$wh/active" ] || [ -d "$wh/runs" ] && r=started || r=none
expect "a wish starts no run" "$r" "none"

printf '%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" = 0 ]
