#!/usr/bin/env bash
# Hook for the inbox page's read tools (mcp__claude-artifacts__db_list, db_get, db_query).
#
# Those tools save nothing, and the guard lets a page approval merge a branch only from
# <burn home>/page-answers/<session>/answers. When the session that holds a burn run reads the
# `answers` collection of its own inbox page, this saves what the tool returned there, one file
# an answer. page_merge_approved in guard.sh then checks repo, branch and commit as before.
#
#   PostToolUse: save the answers.
#   PostToolUseFailure: the read failed, so what an earlier read saved is no longer known to be
#     current. Nothing is left.
#
# The folder is a run control, so everything here fails towards "no approval":
# - The saved answers are moved out of the guard's sight before the input is even parsed. They
#   come back only for a read of `items`. A hook that is killed or can't parse leaves none.
# - A db_list or db_query replaces everything saved; a db_get replaces that one answer. An
#   answer that changed or went away since doesn't survive the read that shows it.
# - A read of several pages counts only once its last page is in. Until then: no answers.
# - Answers are taken from tool_response alone, by a real JSON parser. Text in the call (a
#   db_query filter, say) is never read as a response, and the server has to be one that Claude
#   Code or its host supplies (mcp_server.source), not one a repository or a config file defines.
# - A run can't start this script itself with a made-up response: the guard refuses any shell
#   command that names it.
#
# The input's shape is from Claude Code's hooks reference (PostToolUse input, mcp_server) and
# the Agent SDK's McpServerProvenance and McpOutput types. Outside a burn run it costs one bash
# start and prints nothing. No jq or Node: bash 3.2 and any awk.
set -u
input=$(cat)
re='"session_id"[[:space:]]*:[[:space:]]*"([A-Za-z0-9_-]+)"'
[[ $input =~ $re ]] || exit 0
sid=${BASH_REMATCH[1]}
[ -f "${BURN_MY_USAGE_HOME:-$HOME/.burn-my-usage}/active/$sid" ] || exit 0
. "$(dirname "$0")/lib.sh"
[ "$BMU_HOST" = claude-code ] || exit 0

dir="$BMU_HOME/page-answers/$sid"
answers="$dir/answers"  # what the guard reads
pages="$dir/pages"      # the pages so far of a read that isn't finished
lock="$dir/lock"
work="$dir/work.$$"
owned=0

holds_lock() {
  local pid=""
  { IFS= read -r pid <"$lock"; } 2>/dev/null
  [ "$owned" = 1 ] && [ "$pid" = "$$" ]
}
finish() {
  if holds_lock; then rm -rf "$work" "$lock"; else rm -rf "$work"; fi
}
trap finish EXIT
trap 'exit 1' HUP INT TERM

# Exit 2 shows the message to Claude beside the tool's result (the read itself has happened).
fail() {
  rm -rf "$answers" "$pages"
  if [ -e "$answers" ]; then
    echo "burn-my-usage: could not clear the answers saved earlier in $answers. Don't merge anything the page approved: $1" >&2
  else
    echo "burn-my-usage: no page answers are saved now, so none can approve a merge: $1" >&2
  fi
  exit 2
}

mkdir -p "$dir" 2>/dev/null || fail "could not make $dir"

# One hook at a time. noclobber opens the file with O_EXCL (start.sh says why not mkdir). A lock
# still there after several seconds belongs to a hook that was killed, or one that must not
# publish after this: take it away and leave nothing saved.
tries=0
until (set -C; printf '%s\n' "$$" >"$lock") 2>/dev/null; do
  tries=$((tries + 1))
  if [ "$tries" -ge 50 ]; then
    rm -f "$lock"
    fail "another read of the page was still being saved. Read the answers again, one call at a time"
  fi
  sleep 0.1
done
owned=1

rm -rf "$dir"/work.*
mkdir -p "$work/new" || fail "could not make a folder in $dir"
if [ -e "$answers" ]; then
  mv "$answers" "$work/held" 2>/dev/null || fail "the earlier answers could not be moved"
fi

# Makes a folder of answers the current one, unless another hook has given up waiting for this
# one and taken the lock away.
publish() {
  holds_lock || fail "another read of the page overtook this one. Read the answers again, one call at a time"
  [ ! -e "$answers" ] && mv "$1" "$answers" 2>/dev/null || fail "the answers could not be put in place"
}

# Prints a verdict, one field a line: ignore | fail, reason | get, id | list, signature, cursor
# asked for, next cursor. Answers go to $work/new/<id>.json as "key": value lines, the form the
# guard reads: strings stay escaped, so text inside a note can't become a line of its own.
verdict=$(printf '%s' "$input" | LC_ALL=C SA_SID=$sid SA_OUT="$work/new" \
  SA_PAGE=$(config_value inbox_page_id "") awk '
  function bad(why) { if (err == "") err = why; return 0 }
  function ws() { sub(/^[ \t\r\n]+/, "", s) }
  # Parses the JSON value at the start of s into T (type: s n l o a), V (its text as written),
  # N (how many members) and K (an object member name by position), keyed by path. A repeated
  # or escaped name in an object is an error: two readers could disagree on what it says.
  function value(p, depth,    c, k, n, start) {
    if (err != "") return 0
    if (depth > 40) return bad("it is nested too deeply")
    ws()
    c = substr(s, 1, 1)
    start = s
    if (c == "\"") {
      if (!match(s, /^"([^"\\\001-\037]|\\["\\\/bfnrtu])*"/)) return bad("it is not valid JSON")
      T[p] = "s"; V[p] = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1)
      return 1
    }
    if (c == "{" || c == "[") {
      T[p] = (c == "{" ? "o" : "a"); n = 0
      s = substr(s, 2); ws()
      if (substr(s, 1, 1) == (c == "{" ? "}" : "]")) s = substr(s, 2)
      else while (1) {
        n++
        if (c == "{") {
          ws()
          if (!match(s, /^"[^"\\\001-\037]*"/)) return bad("it has a member name that can not be checked")
          k = substr(s, 2, RLENGTH - 2); s = substr(s, RLENGTH + 1); ws()
          if (substr(s, 1, 1) != ":") return bad("it is not valid JSON")
          s = substr(s, 2)
          if ((p, k) in T) return bad("it names a member twice")
          K[p, n] = k
        } else k = n
        if (!value(p SUBSEP k, depth + 1)) return 0
        ws()
        k = substr(s, 1, 1); s = substr(s, 2)
        if (k == ",") continue
        if (k == (c == "{" ? "}" : "]")) break
        return bad("it is not valid JSON")
      }
      N[p] = n
      V[p] = substr(start, 1, length(start) - length(s))
      return 1
    }
    if (match(s, /^(true|false|null)/)) T[p] = "l"
    else if (match(s, /^-?[0-9]+(\.[0-9]+)?([eE][-+]?[0-9]+)?/)) T[p] = "n"
    else return bad("it is not valid JSON")
    V[p] = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1)
    return 1
  }
  function parse(text, p) {
    s = text
    if (!value(p, 0)) return 0
    ws()
    return s == "" ? 1 : bad("it is not valid JSON")
  }
  # The text of a JSON string. Claude Code escapes only control characters as \u, and no
  # control character belongs in these documents, so one is an error.
  function decode(v,    out, i, c) {
    v = substr(v, 2, length(v) - 2)
    out = ""
    while ((i = index(v, "\\")) > 0) {
      c = substr(v, i + 1, 1)
      out = out substr(v, 1, i - 1)
      if (c == "n") out = out "\n"
      else if (c == "t") out = out "\t"
      else if (c == "r") out = out "\r"
      else if (c == "\"" || c == "\\" || c == "/") out = out c
      else { bad("it holds a control character"); return "" }
      v = substr(v, i + 2)
    }
    return out v
  }
  function str(p) { return T[p] == "s" ? V[p] : "" }
  # Writes the object at path p as one answer.
  function save(id, p,    i, k, f, n) {
    if (length(id) > 150 || id !~ /^[A-Za-z0-9_][A-Za-z0-9._-]*$/) return bad("an answer has an id that is not letters, digits, dots, dashes and underscores")
    if (tolower(id) in seen) return bad("two answers have the same id")
    seen[tolower(id)] = 1
    n = N[p]
    for (i = 1; i <= n; i++) if (K[p, i] !~ /^[A-Za-z0-9_]+$/) return bad("an answer has a field name that can not be checked")
    f = ENVIRON["SA_OUT"] "/" id ".json"
    printf "{\n" >f
    for (i = 1; i <= n; i++) { k = K[p, i]; printf "  \"%s\": %s%s\n", k, V[p, k], (i < n ? "," : "") >f }
    printf "}\n" >f
    if (close(f) != 0) return bad("an answer could not be written")
    return 1
  }
  function run(    tool, coll, get, id, resp, n, i, text, L, lines, src, tag, count, sum, p) {
    if (!parse(all, "in")) return bad("")
    I = "in" SUBSEP "tool_input" SUBSEP
    tool = str("in" SUBSEP "tool_name")
    if (tool !~ /^"mcp__claude[-_]artifacts__db_(get|list|query)"$/) { kind = "ignore"; return 1 }
    get = (tool ~ /db_get"$/)
    coll = str(I (get ? "path" : "collection"))
    # Anything that is not plainly a read of items counts as a read of answers, and saves
    # only if it is exactly one.
    if (coll == "\"items\"" || (get && coll ~ /^"items\/[^\/\\]*"$/)) { kind = "ignore"; return 1 }
    if (str("in" SUBSEP "session_id") != "\"" ENVIRON["SA_SID"] "\"") return bad("the call is from another session")
    if (str("in" SUBSEP "hook_event_name") != "\"PostToolUse\"") return bad("the read failed. Read the answers again before merging")
    if (get) {
      if (coll !~ /^"answers\/[A-Za-z0-9_][A-Za-z0-9._-]*"$/) return bad("the path is not answers/<id>")
      id = substr(coll, 10, length(coll) - 10)
    } else if (coll != "\"answers\"") return bad("the collection is not answers")
    if (ENVIRON["SA_PAGE"] !~ /^[A-Za-z0-9-]+$/) return bad("inbox_page_id is not set in config.md")
    if (str(I "slug") != "\"" ENVIRON["SA_PAGE"] "\"") return bad("the slug is not the inbox_page_id in config.md")
    # Any .mcp.json can call its server claude-artifacts; source says where it was defined.
    p = "in" SUBSEP "mcp_server" SUBSEP
    src = str(p "source")
    if (src != "\"sdk\"" && src != "\"claudeai\"" && !(T[p "built_in"] == "l" && V[p "built_in"] == "true")) {
      gsub(/[^A-Za-z]/, "", src)
      return bad("Claude Code did not say the claude-artifacts server is its own (source: " (src == "" ? "none" : substr(src, 1, 20)) ")")
    }

    # The response: text, a list of text blocks, or either of those under "content".
    resp = "in" SUBSEP "tool_response"
    if (T[resp] == "o") {
      if ((resp, "isError") in T && V[resp, "isError"] != "false") return bad("the read failed. Read the answers again before merging")
      resp = resp SUBSEP "content"
    }
    if (T[resp] == "s") text = decode(V[resp])
    else if (T[resp] == "a" && N[resp] > 0) {
      n = N[resp]
      for (i = 1; i <= n; i++) {
        p = resp SUBSEP i
        if (str(p SUBSEP "type") != "\"text\"" || T[p, "text"] != "s") return bad("the response is not text")
        text = text (i > 1 ? "\n" : "") decode(V[p, "text"])
      }
    } else return bad("the response has a shape this version does not know")
    if (err != "") return 0
    sig = tool " " V[I "where"] " " V[I "orderBy"] " " V[I "asLevel"]
    asked = str(I "cursor")
    if (asked == "\"\"") asked = ""
    if (T[I "cursor"] != "" && T[I "cursor"] != "s") return bad("the cursor is not text")

    # Line 1 is the summary. With documents, it names a tag made up for this response; then
    # the opening tag, one document a line, and the closing tag.
    lines = split(text, L, "\n")
    split("", T); split("", V); split("", N); split("", K)
    if (!parse(L[1], "sum")) return 0
    sum = "sum" SUBSEP
    if (T["sum"] != "o") return bad("the response has no summary")
    more = str(sum "nextCursor")
    if (more == "\"\"") more = ""
    if (get) {
      if (more != "" || asked != "") return bad("the answer is too large to save")
      kind = "get"; result = id
      if (V[sum "exists"] == "false" && lines == 1) return 1
      if (V[sum "exists"] != "true") return bad("the summary does not say whether the answer exists")
    } else {
      if (T[sum "nextCursor"] != "s") return bad("the summary does not say whether there is another page")
      kind = "list"
      if (T[sum "docs"] == "a" && N[sum "docs"] == 0 && lines == 1) return 1
    }
    count = V[sum "count"]
    if (T[sum "count"] != "n" || count !~ /^[1-9][0-9]*$/ || length(count) > 6) return bad("the summary has no count")
    count += 0
    if (get && count != 1) return bad("one answer was asked for and more came back")
    tag = str(sum "notice")
    if (!match(tag, /wrapped in a tag named untrusted-document-[0-9a-f]+ /)) return bad("the summary names no document tag")
    tag = substr(tag, RSTART, RLENGTH - 1)
    sub(/^.* /, "", tag)
    if (L[2] != "<" tag ">" || L[count + 3] != "</" tag ">") return bad("the documents are cut short, or do not match the count")
    for (i = 3; i < count + 3; i++) {
      split("", T); split("", V); split("", N); split("", K)
      if (!parse(L[i], "d")) return 0
      if (T["d"] != "o") return bad("a document is not an object")
      if (get) { if (!save(id, "d")) return 0; continue }
      id = str("d" SUBSEP "id")
      id = substr(id, 2, length(id) - 2)
      # A document too large to show comes without its data. It approves nothing.
      if (!(("d", "data") in T) && V["d", "tooLarge"] == "true") continue
      if (T["d", "data"] != "o") return bad("a document has no data")
      if (!save(id, "d" SUBSEP "data")) return 0
    }
    return 1
  }
  { all = all $0 "\n" }
  END {
    run()
    if (err != "") { print "fail"; print err; exit }
    print kind
    if (kind == "get") print result
    if (kind == "list") { gsub(/[\r\n]/, " ", sig); print sig; print asked; print more }
    print "end"
  }' 2>/dev/null) || fail "the response could not be read"

{ IFS= read -r kind; IFS= read -r a; IFS= read -r b; IFS= read -r c; IFS= read -r d; } <<EOF
$verdict
EOF

case "$kind" in
  ignore)
    [ ! -e "$work/held" ] || publish "$work/held"
    ;;
  get)
    [ "$b" = end ] || fail "the response could not be read"
    rm -rf "$pages"
    mkdir -p "$work/held" && rm -f "$work/held/$a.json" && [ ! -e "$work/held/$a.json" ] ||
      fail "the earlier copy of $a could not be removed"
    if [ -e "$work/new/$a.json" ]; then
      mv "$work/new/$a.json" "$work/held/$a.json" || fail "the answer could not be saved"
    fi
    publish "$work/held"
    ;;
  list)
    [ "$d" = end ] || fail "the response could not be read"
    set_aside="$work/new"
    if [ -n "$b" ]; then
      # A later page: only the one that follows the pages already here.
      [ -f "$pages/state" ] && [ "$(cat "$pages/state")" = "$a
$b" ] || fail "this page doesn't follow the one read before it. Read the answers again from the first page"
      for f in "$work/new"/*; do
        [ -e "$f" ] || continue
        [ ! -e "$pages/docs/${f##*/}" ] && mv "$f" "$pages/docs/" ||
          fail "an answer came back on two pages. Read the answers again from the first page"
      done
      set_aside="$pages/docs"
    else
      rm -rf "$pages"
      [ ! -e "$pages" ] || fail "the pages of an earlier read could not be removed"
    fi
    if [ -z "$c" ]; then
      publish "$set_aside"
      [ ! -e "$pages" ] || rm -rf "$pages"
    else
      if [ -z "$b" ]; then
        mkdir "$pages" && mv "$work/new" "$pages/docs" || fail "the first page could not be kept"
      fi
      printf '%s\n%s\n' "$a" "$c" >"$pages/state" || fail "the page could not be kept"
    fi
    ;;
  fail) fail "$a" ;;
  *) fail "the response could not be read" ;;
esac
exit 0
