#!/usr/bin/env bash
# Behavioral checks on synthetic repositories only.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
s="$here/../skills/burn-my-usage/scripts"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export BURN_MY_USAGE_HOME="$tmp/home"
unset CLAUDE_CODE_SESSION_ID
mkdir -p "$tmp/code/app" "$tmp/home/active"
g() { git -c user.name=Fixture -c user.email=fixture@example.com -c init.defaultBranch=main "$@"; }
repo="$tmp/code/app"
g -C "$repo" init -q
printf 'original\n' >"$repo/source.txt"
g -C "$repo" add source.txt
g -C "$repo" commit -qm initial
before=$(git -C "$repo" rev-parse HEAD)
printf 'user work\n' >"$repo/unfinished.txt"
printf '%s\n' "$tmp/code" >"$tmp/home/roots.txt"
now=$(date +%s)
printf '{"captured_at":%s,"rate_limits":{"seven_day":{"used_percentage":5,"resets_at":%s}}}\n' "$now" "$((now+3600))" >"$tmp/home/usage.json"
touch "$tmp/home/active/one" "$tmp/home/active/two"
mkdir "$tmp/home/run.lock"
printf 'claude-code\none\none\n' >"$tmp/home/run.lock/owner"
pass=0
assert() { if eval "$2"; then pass=$((pass + 1)); else echo "FAIL $1"; exit 1; fi; }
out=$(bash "$s/work-item.sh" start one "$repo" repair)
wt=$(printf '%s\n' "$out" | sed -n 's/^WORKTREE=//p')
assert "linked worktree created" '[ -f "$wt/.git" ]'
assert "original branch remains main" '[ "$(git -C "$repo" symbolic-ref --short HEAD)" = main ]'
assert "user uncommitted file untouched" '[ "$(cat "$repo/unfinished.txt")" = "user work" ]'
assert "start is idempotent for owner" 'bash "$s/work-item.sh" start one "$repo" repair | grep -q WORKTREE'
assert "another session cannot finish" '! bash "$s/work-item.sh" finish two "$repo" repair >/dev/null 2>&1'
printf 'new behavior\n' >>"$wt/source.txt"
g -C "$wt" add source.txt
assert "ordinary staged source passes" 'bash "$s/leak-check.sh" "$wt"'
assert "dirty worktree cannot finish" '! bash "$s/work-item.sh" finish one "$repo" repair >/dev/null 2>&1'
# Fake credential generated at runtime, never a real account value.
printf '%s%s\n' ghp_ AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA >"$wt/fake.txt"
g -C "$wt" add fake.txt
set +e
hits=$(bash "$s/leak-check.sh" "$wt"); rc=$?
set -e
assert "synthetic token blocks commit" '[ "$rc" = 1 ]'
assert "report names location" 'case "$hits" in *fake.txt:1:*) true ;; *) false ;; esac'
assert "report never echoes matching value" 'case "$hits" in *AAAAAAAA*) false ;; *) true ;; esac'
printf 'synthetic placeholder\n' >"$wt/fake.txt"
g -C "$wt" add fake.txt
assert "replacement is clean" 'bash "$s/leak-check.sh" "$wt"'
assert "missing repository fails closed" '! bash "$s/leak-check.sh" "$tmp/missing" >/dev/null 2>&1'
g -C "$wt" commit -qm repair
out=$(bash "$s/work-item.sh" finish one "$repo" repair)
assert "verified backup produced" 'case "$out" in *BACKUP=*) true ;; *) false ;; esac'
assert "clean owned worktree removed" '[ ! -e "$wt" ]'
assert "default history unchanged" '[ "$(git -C "$repo" rev-parse HEAD)" = "$before" ]'
assert "branch retained" 'git -C "$repo" rev-parse --verify "burn/$(date +%Y-%m-%d)-repair" >/dev/null'
assert "handoff records tip and backup" 'grep -q "State: saved" "$tmp/home/handoffs/app/one-repair.md"'
assert "scope escape refused" '! bash "$s/work-item.sh" start one "$repo/../.." escape >/dev/null 2>&1'
branch="burn/$(date +%Y-%m-%d)-repair"
printf 'claude-code\ntwo\ntwo\n' >"$tmp/home/run.lock/owner"
out=$(bash "$s/work-item.sh" resume two "$repo" repair "$branch")
wt=$(printf '%s\n' "$out" | sed -n 's/^WORKTREE=//p')
assert "approved existing branch can resume in another session" '[ -f "$wt/.git" ]'
bash "$s/work-item.sh" finish two "$repo" repair >/dev/null
assert "resume preserves original default history" '[ "$(git -C "$repo" rev-parse HEAD)" = "$before" ]'
# A bare repository name is found under the roots, from any folder.
printf 'claude-code\none\none\n' >"$tmp/home/run.lock/owner"
out=$(cd "$tmp" && bash "$s/work-item.sh" start one app byname)
wt=$(printf '%s\n' "$out" | sed -n 's/^WORKTREE=//p')
assert "a bare repository name is found under the roots" '[ -f "$wt/.git" ]'
assert "the bare name finishes too" '(cd "$tmp" && bash "$s/work-item.sh" finish one app byname >/dev/null)'
set +e
err=$(cd "$tmp" && bash "$s/work-item.sh" start one missing nothing 2>&1)
set -e
assert "an unknown name says to pass the path" 'case "$err" in *roots.txt*path*) true ;; *) false ;; esac'
g -C "$tmp/code" init -q "group/app"
set +e
err=$(cd "$tmp" && bash "$s/work-item.sh" start one app twice 2>&1)
set -e
assert "an ambiguous name lists the candidates" 'case "$err" in *"more than one"*group/app*) true ;; *) false ;; esac'
assert "an ambiguous name creates nothing" '[ ! -e "$tmp/home/owned/one/app-twice" ]'
# Ideas a run builds before the user has said yes: build_ideas is how many may wait at once, in every
# repository together, and the script does the counting.
i="$tmp/ideas"
mkdir -p "$i"
printf '%s\n%s\n' "$tmp/code" "$i" >"$tmp/home/roots.txt"
for r in one two three; do
  g -C "$i" init -q "$r"
  g -C "$i/$r" commit -q --allow-empty -m init
done
idea() { # what is said when it is refused, or nothing
  set +e
  err=$(bash "$s/work-item.sh" start one "$i/$1" "$2" 2>&1)
  rc=$?
  set -e
}
made() { [ "$rc" = 0 ] && [[ $err == *"BRANCH=burn/"* ]]; }
refused() { [ "$rc" = 2 ] && [[ $err == *"$1"* ]] && [ ! -e "$tmp/home/owned/one/$2" ]; }
today=$(date +%Y-%m-%d)
work() { # a commit on an idea's branch, whose worktree is then finished
  wt=$(sed -n 1p "$tmp/home/owned/one/$1")
  g -C "$wt" commit -q --allow-empty -m work
  bash "$s/work-item.sh" finish one "$i/${1%%-*}" "${1#*-}" >/dev/null
}
idea one idea-ghost
assert "no build_ideas line, as in a config from before it: none is built" 'refused "allows 0 of the run" one-idea-ghost'
printf -- '- build_ideas: some\n' >"$tmp/home/config.md"
idea one idea-ghost
assert "a value that isn't a number builds none" 'refused "not a number" one-idea-ghost'
printf -- '- build_ideas: 2      # comment\n' >"$tmp/home/config.md"
idea one idea-ghost
assert "the first one starts" made
idea one idea-ghost
assert "asked for again, it is the same one" '[ "$rc" = 0 ] && [[ $err == *WORKTREE=* ]]'
idea two idea-lap
assert "a second, elsewhere, starts" made
idea three idea-tunnel
assert "one too many is refused in a third repository, though neither has a commit yet" 'refused "allows 2 of the run" three-idea-tunnel'
assert "and the refusal names those that wait" '[[ $err == *"one burn/$today-idea-ghost"* && $err == *"two burn/$today-idea-lap"* ]]'
work one-idea-ghost
idea three idea-tunnel
assert "a finished one still waits for the user" 'refused "allows 2" three-idea-tunnel'
idea three tunnel-lights
assert "ordinary work isn't held up by them" made
idea three idealist
assert "nor is a name that only starts like it" made
g -C "$i/one" merge -q --no-ff -m merge "burn/$today-idea-ghost"
idea three idea-tunnel
assert "one the user merged makes room" made
work two-idea-lap
g -C "$i/two" branch -q -D "burn/$today-idea-lap"
idea one idea-rain
assert "and so does one they binned" made
# Full again, with one in one and one in three. A repository can keep its .git elsewhere, or be bare with
# only worktrees; repo-check.sh lists both, so ideas in them count too, and the one behind a worktree once.
g init -q --separate-git-dir "$tmp/elsewhere.git" "$i/apart"
g -C "$i/apart" commit -q --allow-empty -m init
g clone -q --bare "$i/one" "$tmp/bare.git"
g -C "$tmp/bare.git" for-each-ref --format='%(refname)' refs/heads/burn | while read -r r; do g -C "$tmp/bare.git" update-ref -d "$r"; done
g -C "$tmp/bare.git" worktree add -q "$i/bare-main" main
printf -- '- build_ideas: 3\n' >"$tmp/home/config.md"
idea apart idea-kerb
assert "one in a repository whose .git is a file" made
idea bare-main idea-kerb
assert "counts" 'refused "and 3 do" bare-main-idea-kerb'
printf -- '- build_ideas: 4\n' >"$tmp/home/config.md"
idea bare-main idea-kerb
assert "and one in a bare repository's worktree" made
idea two idea-mud
assert "counts as well, once" 'refused "and 4 do" two-idea-mud'
# Names that only hold the word aren't ideas the run built.
printf -- '- build_ideas: 5\n' >"$tmp/home/config.md"
g -C "$i/two" branch -q "burn/$today-add-idea-list"
g -C "$i/two" branch -q "burn/proof-$today-idea-x"
for r in "burn/$today-add-idea-list" "burn/proof-$today-idea-x"; do
  g -C "$i/two" update-ref "refs/heads/$r" "$(g -C "$i/two" commit-tree -p main -m x 'main^{tree}')"
done
idea two idea-mud
assert "an ordinary or a proof branch with idea in its name isn't counted" made
# An approved merge stays local until the user pushes, and is merged all the same.
g init -q --bare "$tmp/two.git"
g -C "$i/two" push -q "$tmp/two.git" main
g -C "$i/two" remote add origin "$tmp/two.git"
g -C "$i/two" fetch -q origin
g -C "$i/two" remote set-head origin main
work two-idea-mud
idea two idea-fog
assert "full" 'refused "and 5 do" two-idea-fog'
g -C "$i/two" merge -q --no-ff -m merge "burn/$today-idea-mud"
idea two idea-fog
assert "one merged locally and not pushed yet makes room" made
# None where they can't be counted: too deep for the search, hidden from it, or beside a repository git
# can't read. Ordinary work goes on there.
printf -- '- build_ideas: 50\n' >"$tmp/home/config.md"
for r in a/b/deep .hidden/shy; do
  mkdir -p "$i/${r%/*}"
  g -C "$i/${r%/*}" init -q "${r##*/}"
  g -C "$i/$r" commit -q --allow-empty -m init
  idea "$r" idea-moss
  assert "none in $r, which isn't counted" "refused \"aren't counted\" ${r##*/}-idea-moss"
  idea "$r" moss
  assert "ordinary work in $r starts" made
done
g -C "$i" init -q broken
printf '[core\n' >"$i/broken/.git/config"
idea two idea-moss
assert "none while git can't read one of them" 'refused "ideas/broken isn" two-idea-moss'
idea two moss
assert "ordinary work isn't held up by that" made
rm -r "$i/broken"
printf '%s\n%s\n%s\n' "$tmp/code" "$i" "$tmp/unplugged" >"$tmp/home/roots.txt"
idea two idea-moss
assert "nor while one of the folders is gone" 'refused "unplugged isn" two-idea-moss'
printf '%s\n%s\nold/repos\n' "$tmp/code" "$i" >"$tmp/home/roots.txt"
idea two idea-moss
assert "nor beside a line that names no folder in full" 'refused "old/repos isn" two-idea-moss'
# roots.txt as an editor on Windows leaves it, with the comments the guard allows.
printf '# mine\r\n%s\r\n\r\n%s   # and more\r\n%s\r\n' "$tmp/code" "$tmp/code" "$i" >"$tmp/home/roots.txt"
idea two idea-moss
assert "one again without it, whatever ends the lines" made
printf -- '- build_ideas: 1\n' >"$tmp/home/config.md"
idea three idea-fern
assert "and those in a folder named like that count" 'refused "allows 1 of the run" three-idea-fern'
rm -r "$i"
printf '%s\n' "$tmp/code" >"$tmp/home/roots.txt"
# A repository with an origin: the item starts from origin's default branch, but must not
# track it, or a bare git push from the worktree would aim at the default branch.
g clone -q "$repo" "$tmp/code/cloned"
out=$(bash "$s/work-item.sh" start one "$tmp/code/cloned" upstream)
wt=$(printf '%s\n' "$out" | sed -n 's/^WORKTREE=//p')
assert "item from origin's default has a worktree" '[ -f "$wt/.git" ]'
assert "item starts at origin's default" '[ "$(git -C "$wt" rev-parse HEAD)" = "$before" ]'
assert "new burn branch has no upstream" '! git -C "$wt" rev-parse -q --verify "@{upstream}" >/dev/null 2>&1'
# A proof worktree: a throwaway burn/proof-* branch from the item's branch, where edits that
# break the code show a new check catches it, then discard resets and removes everything.
item_branch=$(git -C "$wt" symbolic-ref --short HEAD)
printf 'checked behaviour\n' >>"$wt/source.txt"
g -C "$wt" commit -qam "new check"
item_tip=$(git -C "$wt" rev-parse HEAD)
out=$(bash "$s/work-item.sh" proof one "$tmp/code/cloned" upstream "$item_branch")
pwt=$(printf '%s\n' "$out" | sed -n 's/^WORKTREE=//p')
pbranch=$(printf '%s\n' "$out" | sed -n 's/^BRANCH=//p')
assert "a proof worktree is made" '[ -f "$pwt/.git" ]'
assert "it is on a burn/proof- branch" 'case "$pbranch" in burn/proof-*-upstream) true ;; *) false ;; esac'
assert "it starts at the item's tip" '[ "$(git -C "$pwt" rev-parse HEAD)" = "$item_tip" ]'
assert "proof is idempotent for its owner" '[ "$(bash "$s/work-item.sh" proof one "$tmp/code/cloned" upstream "$item_branch" | sed -n "s/^WORKTREE=//p")" = "$pwt" ]'
assert "a proof can't start from a non-burn branch" '! bash "$s/work-item.sh" proof one "$tmp/code/cloned" other main >/dev/null 2>&1'
assert "nor from another proof" '! bash "$s/work-item.sh" proof one "$tmp/code/cloned" other2 "$pbranch" >/dev/null 2>&1'
printf 'broken on purpose\n' >"$pwt/source.txt"
printf 'scratch\n' >"$pwt/new-file.txt"
assert "another session can't discard it" '! bash "$s/work-item.sh" discard two "$tmp/code/cloned" upstream >/dev/null 2>&1'
out=$(bash "$s/work-item.sh" discard one "$tmp/code/cloned" upstream)
assert "discard reports the branch" 'case "$out" in *"DISCARDED=$pbranch"*) true ;; *) false ;; esac'
assert "the proof worktree is gone, edits and all" '[ ! -e "$pwt" ]'
assert "the proof branch is deleted" '! git -C "$tmp/code/cloned" rev-parse -q --verify "refs/heads/$pbranch" >/dev/null'
assert "the item's own worktree and tip are untouched" '[ "$(git -C "$wt" rev-parse HEAD)" = "$item_tip" ] && [ "$(tail -n1 "$wt/source.txt")" = "checked behaviour" ]'
assert "discard refuses an item that has no proof" '! bash "$s/work-item.sh" discard one "$tmp/code/cloned" upstream >/dev/null 2>&1'
# An item whose slug ends in -proof is never mistaken for the proof of another item.
out=$(bash "$s/work-item.sh" start one "$tmp/code/cloned" ends-proof)
iwt=$(printf '%s\n' "$out" | sed -n 's/^WORKTREE=//p')
out=$(bash "$s/work-item.sh" proof one "$tmp/code/cloned" ends)
pwt=$(printf '%s\n' "$out" | sed -n 's/^WORKTREE=//p')
assert "a proof of 'ends' is not the item 'ends-proof'" '[ -f "$pwt/.git" ] && [ "$pwt" != "$iwt" ]'
assert "discarding it leaves that item alone" 'bash "$s/work-item.sh" discard one "$tmp/code/cloned" ends >/dev/null && [ -f "$iwt/.git" ]'
# A stacked item starts from another burn/ branch of the same repository, and records it.
c="$tmp/code/cloned"
wi() { bash "$s/work-item.sh" "$@"; }
value() { printf '%s\n' "$out" | sed -n "s/^$1=//p"; }
base_wt=$wt
out=$(wi start one "$c" stacked "$item_branch")
swt=$(value WORKTREE)
sbranch=$(value BRANCH)
owner="$tmp/home/owned/one/cloned-stacked"
note="$tmp/home/handoffs/cloned/one-stacked.md"
assert "a stacked item starts at its base's tip" '[ "$(git -C "$swt" rev-parse HEAD)" = "$item_tip" ] && [ "$item_tip" != "$before" ]'
assert "start names the base" '[ "$(value STACKED_ON)" = "$item_branch" ]'
assert "the owner record keeps the base and its commit" '[ "$(sed -n 2p "$owner")" = "base $item_branch $item_tip" ]'
assert "the handoff keeps them too" 'grep -qx "Stacked on: $item_branch at $item_tip" "$note"'
assert "a stacked branch has no upstream" '! git -C "$swt" rev-parse -q --verify "@{upstream}" >/dev/null 2>&1'
out=$(wi start one "$c" stacked)
assert "start again finds the worktree and names the base" '[ "$(value WORKTREE)" = "$swt" ] && [ "$(value STACKED_ON)" = "$item_branch" ]'
assert "the same base again is fine" 'wi start one "$c" stacked "$item_branch" >/dev/null'
assert "a different base for a started item is refused" '! wi start one "$c" stacked burn/other >/dev/null 2>&1'
assert "so is a base for an item started without one" '! wi start one "$c" upstream "$sbranch" >/dev/null 2>&1'
# Any other base is refused, and nothing is created.
git -C "$c" branch -q feature "$item_tip"
git -C "$c" branch -q burn/merged "$before"
git -C "$c" update-ref refs/remotes/origin/burn/remote-only "$item_tip"
git -C "$c" tag burn/tagged "$item_tip"
out=$(wi proof one "$c" base "$item_branch")
refuse_base() { # base, words the refusal must hold
  local err rc=0 want=$2
  err=$(wi start one "$c" refused "$1" 2>&1) || rc=$?
  assert "base $1 is refused" '[ "$rc" = 2 ] && [[ $err == *"$want"* ]]'
  assert "base $1 creates nothing" '[ ! -e "$tmp/home/owned/one/cloned-refused" ] && [ ! -e "$tmp/home/worktrees/one/cloned-refused" ] && ! git -C "$c" rev-parse -q --verify "refs/heads/burn/$(date +%Y-%m-%d)-refused" >/dev/null'
}
refuse_base feature "only stack on a burn/ branch"
refuse_base main "only stack on a burn/ branch"
refuse_base "$item_tip" "only stack on a burn/ branch"
refuse_base "$item_branch~1" "only stack on a burn/ branch"
refuse_base "$(value BRANCH)" "proof branch"
refuse_base burn/missing "no local branch"
refuse_base burn/remote-only "no local branch"
refuse_base burn/tagged "no local branch"
refuse_base burn/merged "already in"
wi discard one "$c" base >/dev/null
# A branch that exists only in another repository is not a base here.
git -C "$repo" branch -q burn/elsewhere
refuse_base burn/elsewhere "no local branch"
# Proof and discard work from a stacked item and leave it and its base alone.
printf 'stacked change\n' >>"$swt/source.txt"
g -C "$swt" commit -qam "stacked change"
stip=$(git -C "$swt" rev-parse HEAD)
out=$(wi proof one "$c" stacked "$sbranch")
assert "a proof of a stacked item holds both changes" '[ "$(git -C "$(value WORKTREE)" rev-parse HEAD)" = "$stip" ]'
wi discard one "$c" stacked >/dev/null
assert "discard leaves the stacked item and its base" '[ "$(git -C "$swt" rev-parse HEAD)" = "$stip" ] && [ "$(git -C "$c" rev-parse "$item_branch")" = "$item_tip" ] && [ -f "$owner" ]'
# Finish: the bundle restores on its own, with no other branch and no base.
out=$(wi finish one "$c" stacked)
assert "finish names the base" '[ "$(value STACKED_ON)" = "$item_branch" ] && [ -z "$(value BASE_MOVED)" ]'
g clone -q -b "$sbranch" "$(value BACKUP)" "$tmp/restored" 2>/dev/null
assert "the backup restores the whole stack alone" '[ "$(git -C "$tmp/restored" rev-parse HEAD)" = "$stip" ] && git -C "$tmp/restored" merge-base --is-ancestor "$item_tip" HEAD'
assert "finish leaves the base branch and its worktree" '[ "$(git -C "$c" rev-parse "$item_branch")" = "$item_tip" ] && [ -f "$base_wt/.git" ]'
# Resumed in another session, it is still stacked. The base moves meanwhile, and finish says so.
printf 'claude-code\ntwo\ntwo\n' >"$tmp/home/run.lock/owner"
out=$(wi resume two "$c" stacked "$sbranch")
assert "a resumed item is still stacked" '[ "$(value STACKED_ON)" = "$item_branch" ] && grep -qx "Stacked on: $item_branch at $item_tip" "$tmp/home/handoffs/cloned/two-stacked.md"'
printf 'base fix\n' >"$base_wt/fix.txt"
g -C "$base_wt" add fix.txt
g -C "$base_wt" commit -qm "fix the base"
out=$(wi finish two "$c" stacked)
assert "finish saves it and says the base moved" '[ "$(value SAVED)" = "$stip" ] && [[ $(value BASE_MOVED) == *"has commits this branch doesn"* ]]'
assert "the handoff says so too" 'grep -q "^Base moved: " "$tmp/home/handoffs/cloned/two-stacked.md"'
# An item that isn't stacked says nothing about a base.
printf 'claude-code\none\none\n' >"$tmp/home/run.lock/owner"
out=$(wi finish one "$c" upstream)
assert "an ordinary item has no base to report" '[ -n "$(value SAVED)" ] && [ -z "$(value STACKED_ON)" ] && ! grep -q "^Stacked on" "$tmp/home/handoffs/cloned/one-upstream.md"'
printf '%d passed, 0 failed\n' "$pass"
