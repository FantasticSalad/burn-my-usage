#!/usr/bin/env bash
# Tests for scripts/docs-budget.sh, the read-only measure behind recurring check 5.
# Synthetic files only; HOME and CODEX_HOME point into a temp folder.
#   bash tests/docs-budget.test.sh
set -u
here=$(cd "$(dirname "$0")" && pwd)
# DOCS_BUDGET points the suite at another copy, for mutation checks.
script=${DOCS_BUDGET:-"$here/../skills/burn-my-usage/scripts/docs-budget.sh"}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home"
unset CODEX_HOME
mkdir -p "$HOME"
pass=0 fail=0
check() { # label, then a test command
  local label=$1
  shift
  if "$@"; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL $label"; printf '%s\n' "$out" | sed 's/^/    /'; fi
}
has() { printf '%s\n' "$out" | grep -qF -- "$1"; }
hasnt() { ! has "$1"; }
g() { git -c user.name=t -c user.email=t@example.com -c init.defaultBranch=main "$@"; }
nlines() { awk -v n="$1" 'BEGIN { for (i = 1; i <= n; i++) print "line " i }'; }
nbytes() { awk -v n="$1" 'BEGIN { s = ""; while (length(s) < n) s = s "a"; printf "%s", substr(s, 1, n) }'; }
# git runs from inside each fixture: Git Bash doesn't convert a path with an apostrophe for it.
newrepo() { # path
  rm -rf "$1"
  mkdir -p "$1"
  (cd "$1" && g init -q)
}
commit() { (cd "$1" && g add -A && g commit -qm fixture); }
run() { out=$(bash "$script" "$@" 2>&1); code=$?; }

# --- usage -------------------------------------------------------------------------------------
run
check "no repo is a usage error" [ "$code" = 2 ]
run --cap lots "$tmp"
check "a cap that isn't a number is a usage error" [ "$code" = 2 ]
mkdir -p "$tmp/plain"
run "$tmp/plain"
check "a folder that isn't a repository is refused" [ "$code" = 2 ]

# --- a small, clean repo -----------------------------------------------------------------------
r="$tmp/clean"
newrepo "$r"
printf '# Repo\n\nAlways run the tests.\nNever push to main.\n\n```sh\nnever counted\n```\n' >"$r/AGENTS.md"
mkdir -p "$r/docs"
printf 'See [the guide](docs/guide.md), [a section](docs/guide.md#setup) and [web](https://example.com).\n' >"$r/README.md"
printf '# Guide\n\n[back](../README.md) [top](#guide) [mail](mailto:x@example.com)\n' >"$r/docs/guide.md"
commit "$r"
run "$r"
check "a clean repo exits 0" [ "$code" = 0 ]
check "Claude loads AGENTS.md when there is no CLAUDE.md" has $'load\tclaude\t'
check "the load line names the file" has "AGENTS.md"
check "two directive lines, none from inside code" has $'\t2\tAGENTS.md'
check "a clean repo has no findings" hasnt $'warn\t'
check "a clean repo has no errors" hasnt $'error\t'

# --- what loads at startup ---------------------------------------------------------------------
r="$tmp/startup"
newrepo "$r"
mkdir -p "$HOME/.claude/rules" "$HOME/team" "$r/.claude/rules"
printf 'Global rules.\n@~/team/policy.md\n@missing-file.md\nA package: @scope/name and `@not/an/import.md`.\n' >"$HOME/.claude/CLAUDE.md"
printf 'Policy.\n@nested.md\n' >"$HOME/team/policy.md"
printf 'Nested import.\n' >"$HOME/team/nested.md"
printf 'User rule.\n' >"$HOME/.claude/rules/always.md"
printf -- '---\npaths:\n  - "src/**"\n---\nScoped.\n' >"$HOME/.claude/rules/scoped.md"
printf 'Claude file.\n' >"$r/CLAUDE.md"
printf 'Codex file.\n' >"$r/AGENTS.md"
printf 'Repo rule.\n' >"$r/.claude/rules/repo.md"
printf -- '---\npaths: ["src/**"]\n---\nRepo scoped.\n' >"$r/.claude/rules/repo-scoped.md"
commit "$r"
run "$r"
claude=$(printf '%s\n' "$out" | grep $'^load\tclaude')
codex=$(printf '%s\n' "$out" | grep $'^load\tcodex')
inc() { case "$1" in *"$2"*) return 0 ;; esac; return 1; }
exc() { ! inc "$1" "$2"; }
check "the user's CLAUDE.md loads" inc "$claude" "~/.claude/CLAUDE.md"
check "its import loads" inc "$claude" "~/team/policy.md"
check "imports are followed further" inc "$claude" "~/team/nested.md"
check "a user rule without paths loads" inc "$claude" "~/.claude/rules/always.md"
check "a user rule with paths doesn't" exc "$claude" "scoped.md"
check "the repo's CLAUDE.md loads" inc "$claude" "CLAUDE.md"
check "a repo rule without paths loads" inc "$claude" ".claude/rules/repo.md"
check "a repo rule with paths doesn't" exc "$claude" "repo-scoped.md"
check "Claude skips AGENTS.md when the repo has a CLAUDE.md" exc "$claude" ", AGENTS.md"
check "Codex loads the repo's AGENTS.md" inc "$codex" "AGENTS.md"
check "Codex doesn't load CLAUDE.md" exc "$codex" "CLAUDE.md"
check "a missing import is an error" has $'error\tbroken-import\t~/.claude/CLAUDE.md\tmissing-file.md'
check "a package name is not an import" hasnt "scope/name"
check "an import inside code is not an import" hasnt "not/an/import"
check "an error exits 1" [ "$code" = 1 ]
run --no-global "$r"
check "--no-global leaves out the user's files" hasnt "~/.claude"
printf 'Codex global.\n' >"$tmp/codex-global.md"
mkdir -p "$tmp/codexhome"
cp "$tmp/codex-global.md" "$tmp/codexhome/AGENTS.md"
out=$(CODEX_HOME="$tmp/codexhome" bash "$script" "$r" 2>&1)
check "Codex's global file comes from CODEX_HOME" has "codexhome/AGENTS.md"
printf 'Override.\n' >"$r/AGENTS.override.md"
run --no-global "$r"
codex=$(printf '%s\n' "$out" | grep $'^load\tcodex')
check "an override file takes AGENTS.md's place" inc "$codex" "AGENTS.override.md"
rm "$r/AGENTS.override.md" "$HOME/.claude/CLAUDE.md"
rm -rf "$HOME/.claude/rules"

# --- budgets for what loads at startup ---------------------------------------------------------
r="$tmp/budgets"
newrepo "$r"
nlines 200 >"$r/AGENTS.md"
commit "$r"
run "$r"
check "200 lines is within budget" hasnt "startup-lines"
nlines 201 >"$r/AGENTS.md"
run "$r"
check "201 lines is a warning" has $'warn\tstartup-lines\tAGENTS.md\t201\t200'
check "a warning alone exits 0" [ "$code" = 0 ]
nbytes 33000 >"$r/AGENTS.md"
run "$r"
check "past Codex's default cap is an error" has $'error\tcodex-cap\tAGENTS.md\t33000\t32768'
check "and a startup total warning for each agent" has $'warn\tstartup-total\tcodex at startup\t33000\t32768'
check "tokens are estimated at four bytes each" has $'load\tcodex\t33000\t8250'
run --cap 131072 "$r"
check "a raised cap clears the error" hasnt "codex-cap"
check "but not the startup budget" has $'warn\tstartup-total\tclaude at startup'

# --- memory index ------------------------------------------------------------------------------
mem="$tmp/memory/MEMORY.md"
mkdir -p "${mem%/*}"
printf 'Small.\n' >"$r/AGENTS.md"
nlines 160 >"$mem"
run --memory "$mem" "$r"
check "160 lines of memory is fine" hasnt "memory-index"
nlines 161 >"$mem"
run --memory "$mem" "$r"
check "161 lines of memory is a warning" has $'warn\tmemory-index'
nlines 201 >"$mem"
run --memory "$mem" "$r"
check "201 lines of memory is an error" has $'error\tmemory-index'
nbytes 25001 >"$mem"
run --memory "$mem" "$r"
check "25,001 bytes of memory is an error" has $'error\tmemory-index'
run --memory "$tmp/memory/none.md" "$r"
check "a missing memory index is a warning" has $'warn\tmemory-index'
mkdir -p "$HOME/.claude/projects/x/memory"
printf 'x\n' >"$HOME/.claude/projects/x/memory/MEMORY.md"
run --memory "$HOME/.claude/projects/x/memory/MEMORY.md" "$r"
check "the session store is never read" [ "$code" = 2 ]
check "and it says why" has "session store"
run --memory 'C:\Users\x\.Claude\Projects\y\memory\MEMORY.md' "$r"
check "a Windows-style session store path is refused too" [ "$code" = 2 ]

# --- every tracked doc -------------------------------------------------------------------------
r="$tmp/docs"
newrepo "$r"
mkdir -p "$r/docs" "$r/sub" "$r/.claude/rules" "$r/skills/x"
printf 'Small.\n' >"$r/AGENTS.md"
nbytes 100000 >"$r/docs/edge.md"
nbytes 100001 >"$r/docs/big.md"
nbytes 256001 >"$r/docs/huge.md"
nbytes 40001 >"$r/sub/AGENTS.md"
printf -- '---\npaths: ["src/**"]\n---\n' >"$r/.claude/rules/scoped.md"
nbytes 40001 >>"$r/.claude/rules/scoped.md"
nbytes 40001 >"$r/skills/x/SKILL.md"
nbytes 300000 >"$r/untracked.md"
commit "$r"
(cd "$r" && git rm -q --cached untracked.md)
run "$r"
check "100,000 bytes is within budget" hasnt "docs/edge.md"
check "past 100,000 bytes is a warning" has $'warn\tdoc-size\tdocs/big.md\t100001'
check "past 256,000 bytes is an error" has $'error\tdoc-size\tdocs/huge.md\t256001'
check "a nested AGENTS.md past 40,000 bytes is an error" has $'error\ton-demand-size\tsub/AGENTS.md'
check "so is a rule file with paths" has $'error\ton-demand-size\t.claude/rules/scoped.md'
check "a skill body gets only the doc budgets" hasnt "skills/x/SKILL.md"
check "untracked docs aren't measured" hasnt "untracked.md"

# --- links -------------------------------------------------------------------------------------
r="$tmp/links"
newrepo "$r"
mkdir -p "$r/docs"
printf 'Small.\n' >"$r/AGENTS.md"
printf 'here\n' >"$r/docs/ok.md"
printf 'here\n' >"$r/docs/with space.md"
cat >"$r/README.md" <<'EOF'
[ok](docs/ok.md) [anchor](docs/ok.md#part) [query](docs/ok.md?x=1) [title](docs/ok.md "Title")
[gone](docs/gone.md) ![image](img/missing.png) [root](/docs/ok.md) [rootgone](/nowhere.md)
[spaced](<docs/with space.md>) [encoded](docs/with%20space.md) [dir](docs/)
[web](https://example.com/x) [here](#top) [mail](mailto:a@example.com)
`[code](docs/in-code.md)` and [after](docs/after-code.md)

```md
[fenced](docs/fenced.md)
```

[ref]: docs/ok.md
[badref]: docs/bad-ref.md
[^1]: A footnote, not a link.
EOF
printf '[up](../README.md) [sibling](ok.md) [wrong](docs/ok.md)\n' >"$r/docs/nested.md"
commit "$r"
run "$r"
check "a missing target is an error, with file and line" has $'error\tbroken-link\tREADME.md:2\tdocs/gone.md'
check "a missing image too" has $'broken-link\tREADME.md:2\timg/missing.png'
check "a link from the repo root is checked from the root" has $'broken-link\tREADME.md:2\t/nowhere.md'
check "a missing reference definition" has $'broken-link\tREADME.md:12\tdocs/bad-ref.md'
check "a link after inline code is still checked" has "docs/after-code.md"
check "a link inside inline code isn't" hasnt "in-code.md"
check "a link inside a fence isn't" hasnt "fenced.md"
check "links resolve from their own folder" has $'broken-link\tdocs/nested.md:1\tdocs/ok.md'
check "existing targets pass, with anchors, queries, titles, brackets and %20" [ "$(printf '%s\n' "$out" | grep -c broken-link)" = 6 ]
check "a footnote isn't a link" hasnt "README.md:13"

# --- a path with a space and an apostrophe -----------------------------------------------------
r="$tmp/o'brien repo"
newrepo "$r"
printf 'Small.\n' >"$r/AGENTS.md"
printf '[ok](AGENTS.md) [gone](nope.md)\n' >"$r/README.md"
commit "$r"
run --no-global "$r"
check "works from an odd path" has $'broken-link\tREADME.md:1\tnope.md'
check "and loads the root file there" has $'load\tclaude\t7\t1\t0\tAGENTS.md'

# --- read-only ---------------------------------------------------------------------------------
before=$(cd "$r" && git status --porcelain; find "$r" -type f -newer "$r/README.md" | grep -v '/\.git/' || true)
run "$r"
after=$(cd "$r" && git status --porcelain; find "$r" -type f -newer "$r/README.md" | grep -v '/\.git/' || true)
check "nothing in the repo changes" [ "$before" = "$after" ]

echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
