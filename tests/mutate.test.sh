#!/usr/bin/env bash
# Tests for tests/mutate.sh, on a small made-up tree so they take seconds: the real guard suites
# take minutes a copy.
#   bash tests/mutate.test.sh
set -u
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
unset GUARD MUTATE_JOBS
pass=0
fail=0
ok() { # label, command...
  local label=$1
  shift
  if "$@"; then pass=$((pass + 1)); else
    fail=$((fail + 1))
    printf 'FAIL %s\n  exit %s, output: %s\n' "$label" "$rc" "$out"
  fi
}
has() { case "$out" in *"$1"*) return 0 ;; *) return 1 ;; esac; }
hasnt() { ! has "$1"; }
exits() { [ "$rc" = "$1" ]; }

# A guard with two rules and a suite that tests one of them, with one failure of its own.
tree="$tmp/tree"
mkdir -p "$tree/tests" "$tree/scripts" "$tree/.git" "$tree/.hidden"
cp "$here/mutate.sh" "$tree/tests/mutate.sh"
printf 'git\n' >"$tree/.git/marker"
printf 'x\n' >"$tree/.hidden/file"
cat >"$tree/scripts/guard.sh" <<'EOF'
case "$1" in
  push) echo deny ;;
  send) echo deny ;;
  'back\slash\n&') echo deny ;;
esac
echo aaa >/dev/null
EOF
cat >"$tree/tests/guard.test.sh" <<'EOF'
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
echo "$here" >>"$MUTATE_TEST_RAN"
[ -e "$here/../.git" ] && echo "FAIL copied .git"
[ -e "$here/../.hidden/file" ] || echo "FAIL left out a dot folder"
[ -z "${GUARD:-}" ] || echo "FAIL GUARD still points somewhere else"
for a in push push; do
  [ "$(bash "$here/../scripts/guard.sh" "$a")" = deny ] || echo "FAIL [deny] $a in $tmp/repo"
done
[ "$(bash "$here/../scripts/guard.sh" 'back\slash\n&')" = deny ] || echo "FAIL [deny] backslashes"
echo "FAIL already broken in $tmp/repo"
grep -q STOP_EARLY "$here/../scripts/guard.sh" && exit 1
echo "2 passed, 1 failed"
exit 1
EOF
cat >"$tree/tests/other.test.sh" <<'EOF'
name=guard  # not spelled out, so this suite only runs when it is asked for
[ "$(bash "$(dirname "$0")/../scripts/$name.sh" send)" = deny ] || echo "FAIL send"
echo "1 passed, 0 failed"
EOF
cp -R "$tree" "$tmp/before"

export MUTATE_TEST_RAN="$tmp/ran"
mutate() { # edits text, args...
  local text=$1
  shift
  printf '%s\n' "$text" >"$tmp/edits.txt"
  : >"$tmp/ran"
  out=$(bash "$tree/tests/mutate.sh" "$tmp/edits.txt" "$@" 2>&1)
  rc=$?
}

# --- a break a test catches, and one none does ---
mutate '# the push rule goes
name: push rule gone
file: scripts/guard.sh
from:   push) echo deny ;;
to:'
ok "a caught break exits 0" exits 0
ok "a caught break: only its own failures count, repeats included" has '2 new failures: push rule gone'
ok "the unbroken copy's failures are counted apart" has 'unbroken: 1 failures'
ok "a failure the unbroken copy has isn't new, though its temp folder is" hasnt '3 new failures'
ok "both copies ran" test "$(wc -l <"$tmp/ran" | tr -d ' ')" = 2
ok "the copies sit side by side" test "$(sed 's#/[^/]*/tests$##' "$tmp/ran" | sort -u | wc -l | tr -d ' ')" = 1

mutate 'name: send rule gone
file: scripts/guard.sh
from:   send) echo deny ;;
to:   send) ;;

name: push rule gone
file: scripts/guard.sh
from:   push) echo deny ;;
to:   push) ;;'
ok "a break nothing catches exits 1" exits 1
ok "a break nothing catches is named" has '0 new failures: send rule gone   <- no test caught this break'
ok "the edits are made one at a time" has '2 new failures: push rule gone'
ok "the total" has '1 of 2 breaks caught'

GUARD=/nowhere mutate 'file: scripts/guard.sh
from:   send) echo deny ;;
to:' other.test.sh
ok "a named suite runs in place of the guard suites" has '1 new failures: scripts/guard.sh line 1 of the list'
ok "only the named suite ran" test ! -s "$tmp/ran"
GUARD=/nowhere mutate 'file: scripts/guard.sh
from:   push) echo deny ;;
to:'
ok "a GUARD left in the environment doesn't replace the copies" hasnt 'GUARD still points'

# A guard rule tested outside guard*.test.sh still counts, without naming the suite.
printf 'bash "$(dirname "$0")/../scripts/guard.sh" send | grep -q deny || echo "FAIL send, elsewhere"\necho "1 passed, 0 failed"\n' >"$tree/tests/feature.test.sh"
mutate 'file: scripts/guard.sh
from:   send) echo deny ;;
to:'
rm "$tree/tests/feature.test.sh"
ok "any suite that names guard.sh runs by default" has 'feature.test.sh: FAIL send, elsewhere'

# --- text is literal ---
mutate 'file: scripts/guard.sh
from: back\slash\n&
to: a\\b\t&'
ok "backslashes and & are plain text in from and to" has '1 new failures'
mutate 'file: scripts/guard.sh
from:   push) echo deny ;;
from:   send) echo deny ;;
to:   push) ;;
to:   send) ;;' guard.test.sh other.test.sh
ok "text of several lines" has '3 new failures'
mutate 'file: scripts/guard.sh
from: p.sh) echo deny
to: x'
ok "a pattern isn't a match" exits 2

# --- a suite that stops early ---
mutate 'name: stops
file: scripts/guard.sh
from: echo aaa
to: echo STOP_EARLY'
ok "a suite that stops before its end counts as a failure" has '1 new failures: stops'
ok "and says so" has 'the suite stopped before its end'

# --- edits that can't be made are errors, and nothing runs ---
refused() { # label, message, edits, args...
  local label=$1 message=$2
  shift 2
  mutate "$@"
  ok "$label: exit 2" exits 2
  ok "$label: says why" has "$message"
  ok "$label: nothing ran" test ! -s "$tmp/ran"
}
good='file: scripts/guard.sh
from:   push) echo deny ;;
to:'
refused "text not found" "isn't in scripts/guard.sh" "$good

file: scripts/guard.sh
from: no such text
to: x"
refused "text found twice" 'more than once' "$good

file: scripts/guard.sh
from: echo deny
to: x"
refused "text found twice, overlapping" 'more than once' 'file: scripts/guard.sh
from: aa
to: x'
refused "no such file" "isn't there" 'file: scripts/none.sh
from: a
to: b'
refused "a file outside the tree" 'outside the repository' 'file: ../before/scripts/guard.sh
from: aaa
to: b'
refused "an absolute file" 'outside the repository' "file: $tree/scripts/guard.sh
from: aaa
to: b"
refused "from and to the same" 'changes nothing' 'file: scripts/guard.sh
from: aaa
to: aaa'
refused "no to: line" 'has no to: line' 'file: scripts/guard.sh
from: aaa'
refused "an empty from:" 'has no from: text' 'file: scripts/guard.sh
from:
to: b'
refused "a misspelt key" 'expected name:' 'file: scripts/guard.sh
form: aaa
to: b'
refused "two edits run together" 'a second file:' "$good
$good"
refused "an empty list" 'no edits' '# nothing here'
refused "no such suite" 'no suite tests/none.test.sh' "$good" none.test.sh
out=$(bash "$tree/tests/mutate.sh" "$tmp/none.txt" 2>&1); rc=$?
ok "a missing edits file: exit 2" exits 2

# --- several at once give the same answer ---
export MUTATE_JOBS=3
mutate 'name: one
file: scripts/guard.sh
from:   push) echo deny ;;
to:

name: two
file: scripts/guard.sh
from:   send) echo deny ;;
to:

name: three
file: scripts/guard.sh
from: aaa
to: STOP_EARLY'
ok "in parallel: first" has '2 new failures: one'
ok "in parallel: second" has '0 new failures: two'
ok "in parallel: third" has '1 new failures: three'
MUTATE_JOBS=0 refused "a bad MUTATE_JOBS" 'must be a number' "$good"
unset MUTATE_JOBS

out=$(diff -r "$tree" "$tmp/before" 2>&1); rc=$?
ok "the tree itself is never changed" exits 0

printf '%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" = 0 ]
