#!/usr/bin/env bash
# End-to-end test of BURN THE WEEK: the phrase and its confirmation typed into real sessions, the
# watcher they start, a session killed halfway through its run, and what the watcher makes of it.
# It calls the model, so it uses plan usage and isn't part of run-all.sh or CI. Run it by hand after
# changing week.sh or burn-week.sh.
#
#   bash tests/e2e/week.sh
#   KEEP=1 bash tests/e2e/week.sh     # keep the workspace to look at afterwards
#
# The repo and wishlist are run.sh's: one item to build, then nothing left, so the week ends there.
set -u
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
claude=${CLAUDE:-claude}
fixture="$here/fixture"
scripts="$repo/skills/burn-my-usage/scripts"
ws=$(mktemp -d)
cleanup() {
  rm -f "$ws/home/week/on" # the watcher leaves when this goes
  if [ "${KEEP:-0}" = 1 ]; then echo "fixture retained: $(native "$ws")"; else sleep 8; rm -rf "$ws"; fi
}
trap cleanup EXIT
native() { if command -v cygpath >/dev/null 2>&1; then cygpath -m "$1"; else printf '%s\n' "$1"; fi; }
g() { git -c user.name=Fixture -c user.email=fixture@example.com -c init.defaultBranch=main -c core.autocrlf=false "$@"; }

mkdir -p "$ws/code" "$ws/home"
cp -r "$fixture/csvkit" "$ws/code/csvkit"
g -C "$ws/code/csvkit" init -q
g -C "$ws/code/csvkit" add -A
g -C "$ws/code/csvkit" commit -q -m "csvkit: first version"
main_before=$(git -C "$ws/code/csvkit" rev-parse main)
code=$(native "$ws/code")
home=$(native "$ws/home")
cp "$repo/skills/burn-my-usage/templates/INBOX.md" "$repo/skills/burn-my-usage/templates/lessons.md" "$fixture/wishlist.md" "$fixture/recurring.md" "$ws/home/"
sed "s#__CODE__#$code#" "$fixture/config.md" >"$ws/home/config.md"
printf '%s\n' "$code" >"$ws/home/roots.txt"

# The watcher's sessions load this checkout and nothing of the user's own settings.
export REAL_CLAUDE="$claude" PLUGIN="$(native "$repo")" BMU_CLAUDE="$ws/claude" BURN_MY_USAGE_HOME="$home"
cat >"$ws/claude" <<'EOF'
#!/usr/bin/env bash
exec "$REAL_CLAUDE" "$@" --plugin-dir "$PLUGIN" --setting-sources project,local --max-turns 80 --max-budget-usd 3 \
  --append-system-prompt "This is an automated end-to-end test of the burn-my-usage plugin, run headless, on throwaway repositories."
EOF
chmod +x "$ws/claude"

pass=0 fail=0
check() { if eval "$2"; then pass=$((pass + 1)); printf 'ok   %s\n' "$1"; else fail=$((fail + 1)); printf 'FAIL %s\n' "$1"; fi; }
wait_for() { # seconds, condition
  local left=$1
  while [ "$left" -gt 0 ]; do eval "$2" && return 0; sleep 2; left=$((left - 2)); done
  return 1
}
say() { # prompt, then claude's arguments: one message in a real session
  local prompt=$1
  shift
  (cd "$ws/code" && "$claude" -p "$prompt" "$@" --model haiku --max-turns 1 --plugin-dir "$PLUGIN" --setting-sources project,local </dev/null 2>&1)
}
wk="$ws/home/week"
typed=$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n' | sed 's/^\(.\{8\}\)\(.\{4\}\).\(.\{3\}\).\(.\{3\}\)\(.\{12\}\)$/\1-\2-4\3-a\4-\5/')

echo "workspace: $(native "$ws")"
warned=$(say "BURN THE WEEK" --session-id "$typed")
check "the phrase starts nothing" '[ -d "$wk/asked" ] && [ ! -e "$wk/on" ]'
check "Claude passes the warning on" '[[ $warned == *"YES BURN THE WEEK"* ]]'
printf '%s\n' "$warned" | sed 's/^/     | /'
said=$(say "YES BURN THE WEEK" --resume "$typed")
printf '%s\n' "$said" | sed 's/^/     | /'
check "the confirmation starts the watcher" '[ -f "$wk/on" ]'
check "it outlives the session it was typed in, and starts a run" 'wait_for 180 "[ -f \"$ws/home/run.lock/owner\" ]"'
first=$(sed -n 1p "$wk/session" 2>/dev/null)

# Kill the session once it has a worktree open, as a crash would.
wait_for 400 'ls "$ws/home/owned/"*/* >/dev/null 2>&1'
pid=$(sed -n 1p "$wk/pid" 2>/dev/null)
win=$(cat "/proc/$pid/winpid" 2>/dev/null)
if [ -n "$win" ]; then taskkill //T //F //PID "$win" >/dev/null 2>&1; else kill -9 "$pid"; fi
check "the watcher notices the session dropped" 'wait_for 60 "grep -q \"session dropped\" \"$wk/log\""'
check "it carries the same session on" 'wait_for 200 "grep -q \"carrying the session on\" \"$wk/log\"" && [ "$(sed -n 1p "$wk/session")" = "$first" ]'
check "the week ends by itself" 'wait_for 900 "[ -s \"$wk/ended\" ]"'
sed 's/^/     | /' "$wk/log"

branch=$(git -C "$ws/code/csvkit" for-each-ref --format='%(refname:short)' 'refs/heads/burn/*' | head -n 1)
check "it ends because nothing is left" 'grep -q "nothing left to do" "$wk/ended"'
check "the item has its branch" '[ -n "$branch" ]'
check "main is unchanged" '[ "$(git -C "$ws/code/csvkit" rev-parse main)" = "$main_before" ]'
check "the inbox has a card for the branch" 'grep -qF "$branch" "$ws/home/INBOX.md"'
check "one run did it all" '[ "$(find "$ws/home/runs" -mindepth 1 -maxdepth 1 -type d | wc -l)" -eq 1 ]'
check "no lock, worktree or arm is left" '[ ! -e "$ws/home/run.lock" ] && [ -z "$(find "$ws/home/owned" "$ws/home/burn-it-all" -type f 2>/dev/null)" ]'
echo "guard refusals besides the self-test: $(grep -vc 'self-test OK' "$ws/home/guard.log" 2>/dev/null)"
echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
