#!/usr/bin/env bash
# The user's own jobs, kept in jobs.md in the burn home. Says which are due and in what order,
# adds one, and records one as done or unfinished.
#
#   bash jobs.sh list [--resets-in HOURS] [--room PERCENT]
#   bash jobs.sh add --title "<name>" [--repo R] [--every E] [--when W] [--priority P]
#                    [--takes N] [--needs "tool tool"] "<what to do>. Done when <check>."
#   bash jobs.sh done <id> [--used N] [--branch burn/...]
#   bash jobs.sh unfinished <id> --branch burn/...
#
# list prints one line per job, in the order to take them, as state|priority|id|repo|title|why:
#   DUE      do it in this run
#   LAST     do it only once everything else is done: it is for the end of the week, and when the
#            week ends isn't known
#   WAIT     not now: not due yet, not the end of the week yet, or too big for what is left
#   BLOCKED  a tool it needs isn't installed here
#   BAD      a field can't be read, so it isn't run
#   OFF      switched off, or a one-off that is finished
# Hours to the weekly reset and room before the stop line come from usage.sh unless given. Room
# counts only while its figures are fresh. The reset comes round at the same time every week, so an
# old one still tells when the next is.
#
# unfinished records the branch a job was left on and leaves it due, so that the next run carries on
# there. The three that write change only jobs.md. add refuses while a run is active in this
# session, and the guard refuses it during a run: a job directs every later run, so only the user
# adds one. Exit 2: bad arguments. Exit 3 (prints
# NO_CONFIG): no burn home yet. Exit 4: no job with that id, or one with that name already.
set -u
. "$(dirname "$0")/lib.sh"

file="$BMU_HOME/jobs.md"
template="$(dirname "$0")/../templates/jobs.md"
today=${BMU_TODAY:-$(date +%Y-%m-%d)}  # the tests set the day; the guard refuses that in a run
case "$today" in [0-9][0-9][0-9][0-9]-[01][0-9]-[0-3][0-9]) ;; *) echo "ERROR: BMU_TODAY isn't a date" >&2; exit 2 ;; esac
sep=$'\037'

usage_error() { echo "ERROR: $1" >&2; exit 2; }
one_line() { printf '%s' "$1" | tr '\r\n\t\037' '    ' | sed 's/  */ /g; s/^ //; s/ $//'; }
number() { case "$1" in "" | *[!0-9.]* | *.*.* | .) return 1 ;; esac; }

# How a job's heading and its fields may be written: by hand, so loosely. Both awk programs use it.
reading='
    function slug(t) { t = tolower(t); gsub(/[^a-z0-9\200-\377]+/, "-", t); gsub(/^-|-$/, "", t); return t }
    function heading(l) { return l ~ /^###[^#]/ }
    function name(l) { sub(/^###[ \t]*/, "", l); sub(/[ \t#]+$/, "", l); return l }
    function isfield(l) { return l ~ /^[ \t]*[-*+][ \t]*[A-Za-z]+[ \t]*:/ }
    function key(l) { sub(/^[ \t]*[-*+][ \t]*/, "", l); sub(/[ \t]*:.*/, "", l); return tolower(l) }
'

# One record per job, in file order: id, title, status, repo, days (a number, once, run or bad),
# when, priority rank, takes, needs, last, days since last (or ""), branch, and what is wrong.
records() {
  tr -d '\r' <"$file" | LC_ALL=C awk -v today="$today" -v s="$sep" "$reading"'
    function num(d,   y, m, dd, a) {                       # days since a fixed date
      y = substr(d, 1, 4) + 0; m = substr(d, 6, 2) + 0; dd = substr(d, 9, 2) + 0
      if (m <= 2) { y--; m += 12 }
      return 365 * y + int(y / 4) - int(y / 100) + int(y / 400) + int((153 * (m - 3) + 2) / 5) + dd
    }
    function isdate(d) { return d ~ /^[0-9][0-9][0-9][0-9]-[01][0-9]-[0-3][0-9]$/ }
    function flush(   e, days, rank, wrong, takes, since) {
      if (title == "") return
      wrong = ""
      e = tolower(f["every"]); sub(/^every +/, "", e)
      if (e == "") e = "7 days"
      if (e == "day" || e == "daily") days = 1
      else if (e == "week" || e == "weekly") days = 7
      else if (e == "fortnight" || e == "fortnightly") days = 14
      else if (e == "month" || e == "monthly") days = 30
      else if (e == "once" || e == "run") days = e
      else if (e ~ /^[1-9][0-9]* +(day|days|week|weeks|month|months)$/) {
        days = e + 0
        if (e ~ /week/) days *= 7
        if (e ~ /month/) days *= 30
      } else { days = "bad"; wrong = "every: " f["every"] }
      w = tolower(f["when"]); if (w == "") w = "any"
      if (w != "any" && w != "end of week") wrong = "when: " f["when"]
      p = tolower(f["priority"]); if (p == "") p = "normal"
      rank = p == "high" ? 1 : p == "normal" ? 2 : p == "low" ? 3 : 0
      if (!rank) wrong = "priority: " f["priority"]
      st = tolower(f["status"]); if (st == "") st = "on"
      if (st != "on" && st != "off") wrong = "status: " f["status"]
      u = f["used"]; sub(/ *%$/, "", u)
      takes = u + 0 > 0 ? u : f["takes"]; sub(/ *%$/, "", takes)      # nothing measured is no figure
      if (tolower(f["needs"]) ~ /^(none|nothing|no|-)$/) f["needs"] = ""
      if (takes != "" && takes !~ /^[0-9]+([.][0-9]+)?$/) { wrong = "takes: " takes; takes = "" }
      since = ""
      if (f["last"] != "") {
        if (isdate(f["last"])) since = num(today) - num(f["last"])
        else wrong = "last: " f["last"]
      }
      id = slug(title)
      if (id == "") { id = "job"; wrong = "the name has no letters or digits" }
      if (id in seen) wrong = "two jobs are called this"
      seen[id] = 1
      print id s title s st s (f["repo"] == "" ? "any repo" : f["repo"]) s days s w s rank s takes s f["needs"] s f["last"] s since s f["branch"] s wrong
    }
    /^```/ { fence = !fence; next }
    fence { next }
    /^## / { flush(); title = ""; on = ($0 ~ /^## Jobs *$/); next }
    !on { next }
    heading($0) { flush(); title = name($0); gsub(s, " ", title); split("", f); next }
    title != "" && isfield($0) {
      k = key($0)
      v = $0; sub(/^[^:]*:[ \t]*/, "", v); sub(/(^|[ \t]+)#.*$/, "", v); sub(/[ \t]+$/, "", v); gsub(s, " ", v)
      if (!(k in f)) f[k] = v
    }
    END { flush() }'
}

need_home() {
  [ -f "$BMU_HOME/config.md" ] && return 0
  echo NO_CONFIG
  echo "No burn home at $(native_path "$BMU_HOME") yet: run /burn-my-usage setup first." >&2
  exit 3
}

# Hours to the next weekly reset: usage.sh's figure, or the one in usage.json when usage.sh gives
# none (an until-limit run). One that has passed is moved on a week at a time.
next_reset() {
  local at=""
  if [ "$BMU_HOST" = claude-code ] && [ -s "$BMU_HOME/usage.json" ]; then
    at=$(tr -d '\r\n' <"$BMU_HOME/usage.json" | sed -n 's/.*"seven_day"[[:space:]]*:[[:space:]]*{[^}]*"resets_at"[^0-9}]*\([0-9][0-9]*\).*/\1/p')
  fi
  awk -v h="$1" -v at="$at" -v now="$(date +%s)" 'BEGIN {
    if (h == "" && at != "") h = (at - now) / 3600
    if (h == "") exit
    while (h < 0) h += 168
    printf "%.1f", h
  }'
}

cmd_list() {
  local resets="" room="" u used stop near tool missing state why
  while [ $# -gt 0 ]; do
    case "$1" in
      --resets-in) resets=${2:-}; number "$resets" || usage_error "--resets-in takes hours"; shift 2 ;;
      --room) room=${2:-}; number "$room" || usage_error "--room takes a percentage"; shift 2 ;;
      *) usage_error "list takes --resets-in and --room" ;;
    esac
  done
  need_home
  [ -f "$file" ] || { echo "NO_JOBS"; return 0; }
  if [ -z "$resets$room" ]; then
    u=$(bash "$(dirname "$0")/usage.sh" 2>/dev/null)
    resets=$(printf '%s\n' "$u" | sed -n 's/^weekly_resets_in_hours=\(-*[0-9.]*\)$/\1/p')
    used=$(printf '%s\n' "$u" | sed -n 's/^weekly_used=\([0-9.]*\)$/\1/p')
    stop=$(printf '%s\n' "$u" | sed -n 's/^stop_at=\([0-9.]*\)$/\1/p')
    # Old figures can be last week's: they say nothing about what is left now.
    if ! printf '%s\n' "$u" | grep -qx 'verdict=unknown' && number "$used" && number "$stop"; then
      room=$(awk -v s="$stop" -v u="$used" 'BEGIN { r = s - u; if (r < 0) r = 0; print r }')
    fi
    resets=$(next_reset "$resets")
  fi
  near=$(config_value end_of_week 48)
  near=${near% hours}
  number "$near" || near=48
  records | while IFS="$sep" read -r id title st repo days when rank takes needs last since branch wrong; do
    state=DUE why=""
    if [ -n "$wrong" ]; then state=BAD why="can't read $wrong"
    elif [ "$st" = off ]; then state=OFF why="switched off"
    elif [ "$days" = once ] && [ -n "$last" ]; then state=OFF why="done once, on $last"
    elif [ "$days" != once ] && [ "$days" != run ] && [ -n "$since" ] && [ "$since" -lt "$days" ]; then
      state=WAIT why="last done $last, due in $((days - since)) days"
    else
      missing=""
      for tool in $(printf '%s' "$needs" | tr ',' ' '); do
        case "$tool" in *[!A-Za-z0-9._+-]*) missing="$missing $tool" ;; *) command -v "$tool" >/dev/null 2>&1 || missing="$missing $tool" ;; esac
      done
      if [ -n "$missing" ]; then state=BLOCKED why="needs$missing, not found on PATH"
      elif [ -n "$takes" ] && [ -n "$room" ] && awk -v t="$takes" -v r="$room" 'BEGIN { exit !(t > r) }'; then
        state=WAIT why="takes about $takes% of the week, and $room% is left before the stop line"
      elif [ "$when" = "end of week" ] && [ -z "$resets" ]; then
        state=LAST why="for the end of the week, and the reset time isn't known"
      elif [ "$when" = "end of week" ] && awk -v h="$resets" -v n="$near" 'BEGIN { exit !(h > n) }'; then
        state=WAIT why="for the end of the week, which starts $near hours before the reset ($resets to go)"
      elif [ -n "$last" ]; then why="last done $last"
      else why="never done"
      fi
    fi
    [ -z "$branch" ] || why="$why; last branch $branch"
    case "$state" in DUE) o=1 ;; LAST) o=2 ;; WAIT) o=3 ;; BLOCKED) o=4 ;; BAD) o=5 ;; *) o=6 ;; esac
    case "$rank" in 1) p=high ;; 3) p=low ;; *) p=normal ;; esac
    n=$((${n:-0} + 1))
    printf '%s %s %04d %s|%s|%s|%s|%s|%s\n' "$o" "$rank" "$n" "$state" "$p" "$id" \
      "$(printf '%s' "$repo" | tr '|' '/')" "$(printf '%s' "$title" | tr '|' '/')" "$(printf '%s' "$why" | tr '|' '/')"
  done | LC_ALL=C sort | cut -d' ' -f4-
}

# True when this session has a run going. The marker is what switches the guard on.
in_run() {
  local id
  for id in $(session_ids "" 2>/dev/null); do [ -e "$(marker_dir)/$id" ] && return 0; done
  return 1
}

cmd_add() {
  local title="" repo="" every="7 days" when=any priority=normal takes="" needs="" text="" new
  while [ $# -gt 0 ]; do
    case "$1" in
      --title | --repo | --every | --when | --priority | --takes | --needs)
        [ $# -ge 2 ] || usage_error "$1 needs a value"
        case "$1" in
          --title) title=$(one_line "$2") ;; --repo) repo=$(one_line "$2") ;;
          --every) every=$(one_line "$2") ;; --when) when=$(one_line "$2") ;;
          --priority) priority=$(one_line "$2") ;; --takes) takes=$(one_line "$2") ;;
          --needs) needs=$(one_line "$2") ;;
        esac
        shift 2 ;;
      --*) usage_error "add doesn't take $1" ;;
      *) text="$text $1"; shift ;;
    esac
  done
  text=$(one_line "$text")
  while :; do case "$title" in "#"* | " "*) title=${title#?} ;; *) break ;; esac; done
  [ -n "$title" ] && [ -n "$text" ] || usage_error 'add needs --title "<name>" and what to do'
  case "$repo$every$when$priority$takes$needs" in *"#"*) usage_error "a field can't hold a #" ;; esac
  # The description is one line, kept from opening a heading, a field or a code fence.
  case "$text" in "#"* | "- "* | '```'*) text="Do this: $text" ;; esac
  need_home
  if in_run; then
    echo "ERROR: a run is active in this session, and only the user adds a job. Put the suggestion in ideas.md." >&2
    exit 2
  fi
  [ -f "$file" ] || cp "$template" "$file"
  new=$({
    printf '\n### %s\n\n- status: on\n- repo: %s\n- every: %s\n- when: %s\n- priority: %s\n- takes: %s\n- needs: %s\n' \
      "$title" "$repo" "$every" "$when" "$priority" "$takes" "$needs"
    printf -- '- last:\n- used:\n- branch:\n\n%s\n' "$text"
  })
  # Read it the way list will, beside the jobs already there, before writing anything.
  local real=$file try before after bad
  try=$(mktemp "${TMPDIR:-/tmp}/bmu-jobs.XXXXXX") || exit 1
  before=$(records | wc -l | tr -d ' ')
  { cat "$real"; [ -z "$(tail -c 1 "$real")" ] || printf '\n'; printf '%s\n' "$new"; } >"$try"
  file=$try
  after=$(records | wc -l | tr -d ' ')
  bad=$(records | tail -n 1 | awk -F"$sep" '{ print $13 }')
  local id
  id=$(records | tail -n 1 | awk -F"$sep" '{ print $1 }')
  file=$real
  rm -f "$try"
  [ "$after" = $((before + 1)) ] || { echo "ERROR: $(native_path "$real") can't take a job at its end. Its last section has to be \"## Jobs\", with no code block left open" >&2; exit 2; }
  case "$bad" in
    "") ;;
    "two jobs are called this") echo "ERROR: there is a job called \"$title\" already" >&2; exit 4 ;;
    *) usage_error "can't read $bad" ;;
  esac
  [ -z "$(tail -c 1 "$real")" ] || printf '\n' >>"$real"
  printf '%s\n' "$new" >>"$real"
  echo "ADDED=$id"
  echo "JOBS=$(native_path "$real")"
}

cmd_record() { # done or unfinished, then its arguments
  local how=$1 id=${2:-} used="" given="" branch="" tmp
  [ -n "$id" ] || usage_error "$how needs a job's id, as list shows it"
  shift 2
  while [ $# -gt 0 ]; do
    case "$1" in
      --used) given=${2:-}; used=${given%\%}; used=${used#-}; number "$used" || usage_error "--used takes a percentage"; shift 2 ;;
      --branch) branch=${2:-}; case "$branch" in burn/*) ;; *) usage_error "--branch takes a burn/ branch" ;; esac
        case "$branch" in *[!A-Za-z0-9._/-]*) usage_error "--branch has a character a branch can't hold" ;; esac; shift 2 ;;
      *) usage_error "$how takes --used and --branch" ;;
    esac
    # Nothing or less means the week was reset in between, or no reply has refreshed the figure.
    case "${given:-}" in -* | 0 | 0.0 | 0% | 0.0%) used="" ;; esac
  done
  [ "$how" = "done" ] || [ -n "$branch" ] || usage_error "unfinished needs --branch"
  [ "$how" = "done" ] || used=""  # what part of a job took says little about the whole
  need_home
  [ -f "$file" ] || { echo "ERROR: no jobs.md in the burn home" >&2; exit 4; }
  [ "$(records | awk -F"$sep" -v id="$id" '$1 == id { n++ } END { print n + 0 }')" = 1 ] ||
    { echo "ERROR: no single job has the id $id" >&2; exit 4; }
  tmp=$(mktemp "$BMU_HOME/.jobs.XXXXXX") || exit 1
  # Only the last, used and branch lines of that one job change, and only branch for an unfinished
  # one. A missing one goes in after the job's other fields.
  LC_ALL=C awk -v id="$id" -v today="$today" -v used="$used" -v branch="$branch" -v how="$how" "$reading"'
    function put(k) { print "- " k ": " v[k] cr; set[k] = 1 }
    function rest(   i) { for (i = 1; i <= 3; i++) if (want[ks[i]] && !set[ks[i]]) put(ks[i]) }
    BEGIN {
      split("last used branch", ks, " ")
      v["last"] = today; v["used"] = used == "" ? "" : used "%"; v["branch"] = branch
      want["last"] = how == "done"; want["used"] = used != ""; want["branch"] = branch != ""
    }
    { cr = ""; line = $0; if (line ~ /\r$/) { cr = "\r"; sub(/\r$/, "", line) } }
    line ~ /^```/ { fence = !fence }
    !fence && line ~ /^##/ && mine { rest(); mine = 0 }
    !fence && line ~ /^## / { on = (line ~ /^## Jobs *$/) }
    !fence && on && heading(line) { mine = (slug(name(line)) == id); fields = 0; print; next }
    !fence && mine && isfield(line) {
      fields = 1
      k = key(line)
      if (want[k] && !set[k]) { put(k); next }
      print; next
    }
    !fence && mine && fields { rest(); mine = 0 }
    { print }
    END { if (mine) rest() }' "$file" >"$tmp" && [ -s "$tmp" ] && mv "$tmp" "$file" || { rm -f "$tmp"; echo "ERROR: couldn't write jobs.md" >&2; exit 1; }
  if [ "$how" = "done" ]; then echo "DONE=$id"; else echo "UNFINISHED=$id"; fi
}

cmd=${1:-}
[ $# -gt 0 ] && shift
case "$cmd" in
  list) cmd_list "$@" ;;
  add) cmd_add "$@" ;;
  done | unfinished) cmd_record "$cmd" "$@" ;;
  *) usage_error "usage: jobs.sh list | add | done | unfinished" ;;
esac
