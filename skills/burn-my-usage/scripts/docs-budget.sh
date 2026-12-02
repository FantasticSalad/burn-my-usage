#!/usr/bin/env bash
# Measures one repository's Markdown against the budgets in recurring check 5: the instruction
# files agents load at startup, a memory index, instruction files loaded on demand, every
# tracked doc, and the relative links and imports inside them. Read-only: it changes nothing
# and prints numbers and paths, never what a file says.
#
#   bash docs-budget.sh [--memory <file>] [--cap <bytes>] [--no-global] <repo>
#
#   --memory <file>  the agent's memory index, when the user keeps one outside the session store
#   --cap <bytes>    the Codex cap on project instruction files, if the user raised it (32768)
#   --no-global      leave out the user's own instruction files
#
# Findings, tab-separated: <error|warn> <rule> <path> <measured> <limit>. One line per agent:
# load <agent> <bytes> <about this many tokens> <directive lines> <files>. Lines come in any
# order. Exit 1 when a finding is an error, 0 otherwise, 2 on bad usage.
set -u

usage() { sed -n '2,15p' "$0" >&2; exit 2; }

memory="" cap=32768 global=1
while [ $# -gt 0 ]; do
  case "$1" in
    --memory) [ $# -ge 2 ] || usage; memory=$2; shift 2 ;;
    --cap) [ $# -ge 2 ] || usage; cap=$2; shift 2 ;;
    --no-global) global=0; shift ;;
    -*) usage ;;
    *) break ;;
  esac
done
[ $# -eq 1 ] || usage
case "$cap" in '' | *[!0-9]*) usage ;; esac
[ -d "$1" ] || { echo "docs-budget: no such folder: $1" >&2; exit 2; }
repo=$(cd "$1" && pwd)
# git runs from inside the repo, never with -C: on Windows, git is a native program, and Git
# Bash doesn't convert a path with an apostrophe in it for one.
tracked_docs() { (cd "$repo" && git ls-files -z -- '*.md' '*.MD' '*.markdown'); }
(cd "$repo" && git rev-parse --git-dir) >/dev/null 2>&1 || { echo "docs-budget: not a git repository: $1" >&2; exit 2; }

# Budgets, with sources in the plugin's docs/DOCS-BUDGET.md.
STARTUP_LINES=200                         # Claude Code's recommended length per instruction file
STARTUP_TOTAL=32768                       # Codex's default cap on project instruction files
MEMORY_LINES=200 MEMORY_BYTES=25000       # Claude Code loads no more of its memory index
MEMORY_WARN_LINES=160 MEMORY_WARN_BYTES=20000
ON_DEMAND=40000                           # characters Claude Code loads of a nested file
DOC_WARN=100000                           # about one 25,000-token read
DOC_MAX=256000                            # a whole-file read is refused above 256 KB

errors=0
finding() { # level rule path measured limit
  [ "$1" = error ] && errors=$((errors + 1))
  printf '%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" "$5"
}
show() { # a path as the report shows it
  case "$1" in
    "$repo"/*) printf '%s' "${1#"$repo"/}" ;;
    "$HOME"/*) printf '~/%s' "${1#"$HOME"/}" ;;
    *) printf '%s' "$1" ;;
  esac
}
bytes() { wc -c <"$1" | tr -d ' '; }
lines() { awk 'END { print NR }' "$1"; }  # counts a last line with no newline too
canon() { # an existing file's path with . and .. resolved
  local d
  d=$(cd "${1%/*}" 2>/dev/null && pwd) || { printf '%s' "$1"; return; }
  printf '%s/%s' "$d" "${1##*/}"
}

# Lines that read as rules, outside code: a rough count of instructions, reported, not judged.
directives() {
  awk '
    { sub(/\r$/, "") }
    /^[[:space:]]*(```|~~~)/ { fence = !fence; next }
    fence { next }
    { l = tolower($0); if (l ~ /(^|[^a-z])(always|never|must|do not|don'\''t|avoid|prefer)([^a-z]|$)/) n++ }
    END { print n + 0 }' "$1"
}

# @imports outside code, as written. Only targets with a file extension count, so a package
# name such as @scope/name is never taken for a file.
imports() {
  awk '
    { sub(/\r$/, "") }
    /^[[:space:]]*(```|~~~)/ { fence = !fence; next }
    fence { next }
    {
      line = $0
      gsub(/`[^`]*`/, "", line)
      n = split(line, w, /[[:space:]]+/)
      for (i = 1; i <= n; i++) {
        t = w[i]
        if (substr(t, 1, 1) != "@") continue
        t = substr(t, 2)
        sub(/[.,;:)]+$/, "", t)
        if (t ~ /\.[A-Za-z0-9]+$/) print t
      }
    }' "$1"
}

resolve() { # import target, importing file
  case "$1" in
    "~/"*) printf '%s/%s' "$HOME" "${1#\~/}" ;;
    /* | [A-Za-z]:[/\\]*) printf '%s' "$1" ;;
    *) printf '%s/%s' "${2%/*}" "$1" ;;
  esac
}

# A rule file whose frontmatter has paths: loads only when matching files are touched.
scoped() {
  awk 'NR == 1 { sub(/\r$/, ""); if ($0 != "---") exit 1; next }
       { sub(/\r$/, "") }
       /^---[[:space:]]*$/ { exit 1 }
       /^paths[[:space:]]*:/ { found = 1; exit 0 }
       END { if (!found) exit 1 }' "$1"
}

# --- what loads at startup ---------------------------------------------------------------------
# Claude Code, default setting: the user's CLAUDE.md, the repo's CLAUDE.md files (or AGENTS.md
# when it has none), rule files without paths:, and what each imports, four hops deep.
claude_files=""
add_claude() { # file depth
  local f t p
  [ -f "$1" ] || return 0
  f=$(canon "$1")
  case $'\n'"$claude_files" in *$'\n'"$f"$'\n'*) return 0 ;; esac
  claude_files="$claude_files$f"$'\n'
  [ "$2" -lt 4 ] || return 0
  while IFS= read -r t; do
    p=$(resolve "$t" "$f")
    if [ -f "$p" ]; then
      add_claude "$p" $(($2 + 1))
    else
      finding error broken-import "$(show "$f")" "$t" exists
    fi
  done < <(imports "$f")
}
add_rules() { # folder
  local r
  [ -d "$1" ] || return 0
  while IFS= read -r r; do
    scoped "$r" || add_claude "$r" 0
  done < <(find "$1" -type f -name '*.md' | LC_ALL=C sort)
}
if [ "$global" = 1 ]; then
  add_claude "$HOME/.claude/CLAUDE.md" 0
  add_rules "$HOME/.claude/rules"
fi
if [ -f "$repo/CLAUDE.md" ] || [ -f "$repo/CLAUDE.local.md" ] || [ -f "$repo/.claude/CLAUDE.md" ]; then
  for n in CLAUDE.md CLAUDE.local.md .claude/CLAUDE.md; do add_claude "$repo/$n" 0; done
else
  for n in AGENTS.md .claude/AGENTS.md; do add_claude "$repo/$n" 0; done
fi
add_rules "$repo/.claude/rules"

# Codex: the user's AGENTS.md and the repo's, an override file taking each one's place. Codex
# stops loading project files at its cap, so past it, instructions are lost.
codex_files=""
codex_home=${CODEX_HOME:-$HOME/.codex}
if [ "$global" = 1 ]; then
  for n in AGENTS.override.md AGENTS.md; do
    [ -f "$codex_home/$n" ] && { codex_files="$(canon "$codex_home/$n")"$'\n'; break; }
  done
fi
for n in AGENTS.override.md AGENTS.md; do
  if [ -f "$repo/$n" ]; then
    codex_files="$codex_files$(canon "$repo/$n")"$'\n'
    b=$(bytes "$repo/$n")
    [ "$b" -le "$cap" ] || finding error codex-cap "$n" "$b" "$cap"
    break
  fi
done

load() { # agent, files one per line
  local f total=0 dirs=0 names=""
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    total=$((total + $(bytes "$f")))
    dirs=$((dirs + $(directives "$f")))
    names="$names${names:+, }$(show "$f")"
  done <<EOF
$2
EOF
  printf 'load\t%s\t%s\t%s\t%s\t%s\n' "$1" "$total" "$((total / 4))" "$dirs" "${names:-none}"
  [ "$total" -le "$STARTUP_TOTAL" ] || finding warn startup-total "$1 at startup" "$total" "$STARTUP_TOTAL"
}
load claude "$claude_files"
load codex "$codex_files"

while IFS= read -r f; do
  [ -n "$f" ] || continue
  l=$(lines "$f")
  [ "$l" -le "$STARTUP_LINES" ] || finding warn startup-lines "$(show "$f")" "$l" "$STARTUP_LINES"
done < <(printf '%s%s' "$claude_files" "$codex_files" | awk 'NF && !seen[$0]++')

# --- memory index ------------------------------------------------------------------------------
if [ -n "$memory" ]; then
  m=$(printf '%s' "${memory//\\//}" | tr 'A-Z' 'a-z')
  case "$m" in
    */.claude/projects/*) echo "docs-budget: won't read the session store: $memory" >&2; exit 2 ;;
  esac
  if [ -f "$memory" ]; then
    ml=$(lines "$memory") mb=$(bytes "$memory")
    if [ "$ml" -gt "$MEMORY_LINES" ] || [ "$mb" -gt "$MEMORY_BYTES" ]; then
      finding error memory-index "$(show "$memory")" "$ml lines, $mb bytes" "$MEMORY_LINES lines, $MEMORY_BYTES bytes"
    elif [ "$ml" -gt "$MEMORY_WARN_LINES" ] || [ "$mb" -gt "$MEMORY_WARN_BYTES" ]; then
      finding warn memory-index "$(show "$memory")" "$ml lines, $mb bytes" "$MEMORY_WARN_LINES lines, $MEMORY_WARN_BYTES bytes"
    fi
  else
    finding warn memory-index "$(show "$memory")" missing "a file"
  fi
fi

# --- every tracked doc -------------------------------------------------------------------------
# Instruction files below the root and rules with paths: load on demand, cut off after
# ON_DEMAND characters. Sizes are bytes, which are never fewer than characters. Skill bodies
# load another way, with no published cut-off, so they get the doc budgets only.
on_demand() { # repo-relative path
  case "$1" in
    .claude/CLAUDE.md | .claude/AGENTS.md) return 1 ;;
    */AGENTS.md | */CLAUDE.md | */CLAUDE.local.md | */AGENTS.override.md) return 0 ;;
    .claude/rules/*) scoped "$repo/$1" && return 0 ;;
  esac
  return 1
}
while IFS= read -r -d '' rel; do
  [ -f "$repo/$rel" ] || continue
  b=$(bytes "$repo/$rel")
  if [ "$b" -gt "$DOC_MAX" ]; then
    finding error doc-size "$rel" "$b" "$DOC_MAX"
  elif [ "$b" -gt "$DOC_WARN" ]; then
    finding warn doc-size "$rel" "$b" "$DOC_WARN"
  fi
  if on_demand "$rel" && [ "$b" -gt "$ON_DEMAND" ]; then
    finding error on-demand-size "$rel" "$b" "$ON_DEMAND"
  fi
done < <(tracked_docs)

# Relative links, images and reference definitions outside code must lead somewhere. URLs,
# in-page anchors and mail links aren't checked, nor footnotes; a link to a heading is checked
# for its file.
LINKS='
FNR == 1 { fence = 0 }
{ sub(/\r$/, "") }
/^[[:space:]]*(```|~~~)/ { fence = !fence; next }
fence { next }
{
  line = $0
  gsub(/`[^`]*`/, "", line)
  if (match(line, /^[[:space:]]*\[[^]^][^]]*\]:[[:space:]]*[^[:space:]]+/)) {
    t = substr(line, RSTART, RLENGTH)
    sub(/^[[:space:]]*\[[^]^][^]]*\]:[[:space:]]*/, "", t)
    print FILENAME "\t" FNR "\t" t
    next
  }
  while (match(line, /\]\([^)]*\)/)) {
    print FILENAME "\t" FNR "\t" substr(line, RSTART + 2, RLENGTH - 3)
    line = substr(line, RSTART + RLENGTH)
  }
}'
while IFS=$'\t' read -r rel ln target; do
  t=$target
  case "$t" in
    "<"*">"*) t=${t#<}; t=${t%%>*} ;;
    *) t=${t%% *} ;;
  esac
  case "$t" in '' | '#'* | *://* | mailto:* | tel:* | data:*) continue ;; esac
  t=${t%%#*}
  t=${t%%\?*}
  [ -n "$t" ] || continue
  t=${t//%20/ }
  case "$rel" in */*) dir=${rel%/*} ;; *) dir=. ;; esac
  case "$t" in
    /*) p=$repo$t ;;
    [A-Za-z]:[/\\]*) p=$t ;;
    *) p=$repo/$dir/$t ;;
  esac
  [ -e "$p" ] || finding error broken-link "$rel:$ln" "$target" exists
done < <(tracked_docs | (cd "$repo" && xargs -0 awk "$LINKS") 2>/dev/null)

[ "$errors" -eq 0 ]
