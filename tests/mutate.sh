#!/usr/bin/env bash
# Shows that the guard tests can fail: breaks a copy of the code on purpose, one edit at a time,
# and counts the test failures each break causes that the unbroken code doesn't have.
#
#   bash tests/mutate.sh <edits file> [suite ...]
#
# With no suites named it runs every shell suite that names guard.sh, since some of the guard's
# rules are tested beside the feature they protect, not in guard*.test.sh. Name suites as in
# run-all.sh's output (guard-push.test.sh) to run only those. The edits file holds one block per break, with blank lines between:
#
#   # a comment
#   name: force pushes are let through        (optional; shown in the results)
#   file: skills/burn-my-usage/scripts/guard.sh
#   from: the exact text to replace
#   to: what to put there
#
# Text is taken as written after the first space: no quoting, no escapes, no patterns. Repeat
# from: or to: for text of several lines. A bare to: deletes the text. An edit whose text isn't
# in the file, or is there more than once, is an error, and then nothing is run: a break that
# was never made looks the same as a break no test catches.
#
# The working tree is copied, never changed. MUTATE_JOBS=4 runs that many copies at once; the
# default is one, because a few guard tests have a time limit a busy machine can miss.
# Exit: 0 every break caused a new failure, 1 at least one caused none, 2 nothing was tested.
set -u
export LC_ALL=C
unset GUARD
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/.." && pwd)

stop() { printf 'ERROR %s\n' "$1" >&2; exit 2; }

[ $# -ge 1 ] || stop 'usage: bash tests/mutate.sh <edits file> [suite ...]'
edits=$1
shift
[ -f "$edits" ] || stop "no edits file at $edits"
jobs=${MUTATE_JOBS:-1}
case "$jobs" in "" | *[!0-9]* | 0*) stop "MUTATE_JOBS must be a number from 1, not '$jobs'" ;; esac
suites=()
if [ $# -gt 0 ]; then
  for s in "$@"; do
    case "$s" in */* | *\\*) stop "name a suite without its folder: ${s##*/}" ;; esac
    [ -f "$here/$s" ] || stop "no suite tests/$s"
    suites+=("$s")
  done
else
  for s in "$here"/*.test.sh; do
    [ "${s##*/}" != mutate.test.sh ] && grep -q 'guard\.sh' "$s" 2>/dev/null && suites+=("${s##*/}")
  done
  [ ${#suites[@]} -gt 0 ] || stop 'no suite in tests/ names guard.sh'
fi

work=$(mktemp -d) || stop 'could not make a temporary folder'
trap 'rm -rf "$work"' EXIT

# --- read the edits ------------------------------------------------------------------------

nl='
'
names=() files=() froms=() tos=() lines=()
name="" file="" from="" to="" has_from=0 has_to=0 started=0 lineno=0
end_block() {
  [ "$started" = 1 ] || return 0
  local at="the edit at line $started_at"
  [ -n "$file" ] || stop "$at has no file:"
  [ "$has_from" = 1 ] && [ -n "$from" ] || stop "$at has no from: text"
  [ "$has_to" = 1 ] || stop "$at has no to: line (a bare to: deletes the text)"
  [ "$from" != "$to" ] || stop "$at changes nothing: from and to are the same"
  names+=("${name:-$file line $started_at of the list}")
  files+=("$file") froms+=("$from") tos+=("$to") lines+=("$started_at")
  name="" file="" from="" to="" has_from=0 has_to=0 started=0
}
while IFS= read -r line || [ -n "$line" ]; do
  lineno=$((lineno + 1))
  line=${line%$'\r'}
  case "$line" in
    "") end_block; continue ;;
    "#"*) continue ;;
  esac
  [ "$started" = 1 ] || { started=1; started_at=$lineno; }
  key=${line%%:*}
  value=${line#*:}
  value=${value# }
  case "$line" in
    name:*) [ -z "$name" ] || stop "line $lineno: a second name: in one edit"; name=$value ;;
    file:*) [ -z "$file" ] || stop "line $lineno: a second file: in one edit; leave a blank line between edits"; file=$value ;;
    from:*) if [ "$has_from" = 1 ]; then from="$from$nl$value"; else from=$value; has_from=1; fi ;;
    to:*) if [ "$has_to" = 1 ]; then to="$to$nl$value"; else to=$value; has_to=1; fi ;;
    *) stop "line $lineno: expected name:, file:, from: or to:, not '$key'" ;;
  esac
done <"$edits"
end_block
[ ${#files[@]} -gt 0 ] || stop "no edits in $edits"

# --- make the copies -------------------------------------------------------------------------

copy_tree() { # destination
  local e
  mkdir -p "$1" || return 1
  for e in "$root"/* "$root"/.[!.]*; do
    [ -e "$e" ] || continue
    case "${e##*/}" in .git | node_modules) continue ;; esac
    cp -R "$e" "$1/" || return 1
  done
}

# Prints how often the text is in the file, counting overlaps: 0, 1 or 2 (two or more). The
# text goes through the environment because awk -v would read its backslashes as escapes.
occurrences() { # file, text
  MUTATE_FROM=$2 awk '
    { s = s $0 "\n" }
    END {
      f = ENVIRON["MUTATE_FROM"]
      p = index(s, f)
      if (!p) print 0
      else print (index(substr(s, p + 1), f) ? 2 : 1)
    }' "$1"
}
replace_once() { # file, from, to
  MUTATE_FROM=$2 MUTATE_TO=$3 awk '
    { s = s $0 "\n" }
    END {
      f = ENVIRON["MUTATE_FROM"]
      p = index(s, f)
      printf "%s%s%s", substr(s, 1, p - 1), ENVIRON["MUTATE_TO"], substr(s, p + length(f))
    }' "$1" >"$1.broken" && cat "$1.broken" >"$1" && rm "$1.broken"
}

# Every edit is checked before anything runs, and every problem is listed.
bad=0
i=0
while [ $i -lt ${#files[@]} ]; do
  f=${files[$i]}
  problem=""
  case "/$f/" in
    //* | */../* | *\\* | /[A-Za-z]:*) problem="names a file outside the repository, or not with / separators: $f" ;;
    *)
      if [ ! -f "$root/$f" ]; then
        problem="names a file that isn't there: $f"
      else
        case "$(occurrences "$root/$f" "${froms[$i]}")" in
          1) ;;
          0) problem="has from: text that isn't in $f" ;;
          2) problem="has from: text that is in $f more than once; add enough around it to name one place" ;;
          *) problem="could not be checked against $f" ;;
        esac
      fi
      ;;
  esac
  [ -z "$problem" ] || { printf 'ERROR line %s: the edit "%s" %s\n' "${lines[$i]}" "${names[$i]}" "$problem" >&2; bad=1; }
  i=$((i + 1))
done
[ "$bad" = 0 ] || { echo 'Nothing was run.' >&2; exit 2; }

copy_tree "$work/unbroken" || stop 'could not copy the working tree'
i=0
while [ $i -lt ${#files[@]} ]; do
  copy_tree "$work/broken-$i" || stop 'could not copy the working tree'
  t="$work/broken-$i/${files[$i]}"
  replace_once "$t" "${froms[$i]}" "${tos[$i]}" || stop "could not make the edit \"${names[$i]}\""
  cmp -s "$t" "$work/unbroken/${files[$i]}" && stop "the edit \"${names[$i]}\" left the copy unchanged"
  i=$((i + 1))
done

# --- run the suites --------------------------------------------------------------------------

# Writes one line per failure to <copy>.fails: the suite and its FAIL line, with the suite's own
# temporary folder (new each time) taken out. A suite that never prints its "N passed" line
# stopped early, which counts as a failure: its later checks didn't run.
run_suites() { # copy
  local s out
  : >"$1.fails"
  for s in "${suites[@]}"; do
    out="$1.$s.out"
    bash "$1/tests/$s" >"$out" 2>&1 </dev/null
    { grep '^FAIL' "$out"
      grep -Eq '^[0-9]+ passed, [0-9]+ failed' "$out" || echo 'FAIL the suite stopped before its end'
    } | sed -e 's#[^[:space:]"'"'"']*/tmp\.[A-Za-z0-9]*#TMP#g' -e "s/^/$s: /" >>"$1.fails"
  done
}

printf 'Unbroken copy and %d broken: %s\n' "${#files[@]}" "${suites[*]}"
run_suites "$work/unbroken" &
running=1
i=0
while [ $i -lt ${#files[@]} ]; do
  if [ "$running" -ge "$jobs" ]; then wait; running=0; fi
  run_suites "$work/broken-$i" &
  running=$((running + 1))
  i=$((i + 1))
done
wait

base=$(wc -l <"$work/unbroken.fails" | tr -d ' ')
printf 'unbroken: %s failures\n' "$base"
sed 's/^/    /' "$work/unbroken.fails"

survived=0
i=0
while [ $i -lt ${#files[@]} ]; do
  # Failures the unbroken copy doesn't have. Two checks can share a label, so labels are counted.
  awk 'NR == FNR { if (FILENAME == ARGV[1]) { n[$0]++; next } } { if (n[$0] > 0) n[$0]--; else print }' \
    "$work/unbroken.fails" "$work/broken-$i.fails" >"$work/new"
  new=$(wc -l <"$work/new" | tr -d ' ')
  note=""
  [ "$new" -gt 0 ] || { note='   <- no test caught this break'; survived=$((survived + 1)); }
  printf '%s new failures: %s%s\n' "$new" "${names[$i]}" "$note"
  head -n 5 "$work/new" | sed 's/^/    /'
  [ "$new" -le 5 ] || printf '    ... and %d more\n' $((new - 5))
  i=$((i + 1))
done
printf '%d of %d breaks caught\n' $((${#files[@]} - survived)) "${#files[@]}"
[ "$survived" = 0 ]
