# Shared by the burn-my-usage scripts. Source it; don't run it.
# Works on bash 3.2 (macOS), Linux and Git Bash on Windows.

BMU_HOME=${BURN_MY_USAGE_HOME:-$HOME/.burn-my-usage}
# On Windows, keep the home in C:/... form. git and Node are native programs, and Git Bash
# doesn't convert a /c/Users/... path with an apostrophe in it for them: git then made item
# worktrees under C:\tmp or C:\c\Users instead of the burn home.
case "$BMU_HOME" in
  /*) command -v cygpath >/dev/null 2>&1 && BMU_HOME=$(cygpath -m "$BMU_HOME") ;;
esac
BMU_HOST=${BMU_HOST:-claude-code}

valid_host() {
  case "$BMU_HOST" in claude-code|codex) return 0 ;; *) return 1 ;; esac
}

marker_dir() {
  if [ "$BMU_HOST" = codex ]; then printf '%s\n' "$BMU_HOME/active/codex"; else printf '%s\n' "$BMU_HOME/active"; fi
}

# A path that Claude's Read and Write tools accept. On Windows that is C:/Users/x, not the
# /c/Users/x that Git Bash prints.
native_path() {
  if command -v cygpath >/dev/null 2>&1; then
    cygpath -m "$1"
  else
    printf '%s\n' "$1"
  fi
}

# The first "key: value" line in config.md (a leading "- " is allowed), without any trailing
# "# comment". Prints the default when the key is missing or its value is blank, which
# includes a line holding only a comment ("inbox_page:   # ..."), as the template ships them.
config_value() {
  local v=""
  if [ -f "$BMU_HOME/config.md" ]; then
    v=$(sed -n "s/^[[:space:]]*[-*]\{0,1\}[[:space:]]*$1:[[:space:]]*//p" "$BMU_HOME/config.md" |
      head -n 1 | sed 's/^#.*$//; s/[[:space:]]#.*$//; s/[[:space:]]*$//; s/^`//; s/`$//')
  fi
  printf '%s\n' "${v:-${2:-}}"
}

valid_session() {
  case "$1" in
    "" | *[!A-Za-z0-9_-]*) return 1 ;;
  esac
  return 0
}

# The session ids to mark, one per line: the one passed in (the skill's ${CLAUDE_SESSION_ID})
# and CLAUDE_CODE_SESSION_ID, which Claude Code sets for the Bash tool. They are normally the
# same. If they ever differ, both are marked, so the guard can't miss the session. An id that
# was passed but is malformed is an error, not a reason to fall back.
session_ids() {
  local a=${1:-${BMU_SESSION_ID:-}} b=""
  valid_host || return 1
  [ "$BMU_HOST" = claude-code ] && b=${CLAUDE_CODE_SESSION_ID:-}
  if [ -n "$a" ] && ! valid_session "$a"; then
    return 1
  fi
  valid_session "$b" || b=""
  [ -n "$a" ] && echo "$a"
  [ -n "$b" ] && [ "$b" != "$a" ] && echo "$b"
  [ -n "$a$b" ]
}

# Until-limit runs (start.sh --until-limit): no stop line; Claude Code's usage limit ends them.
# until_limit_run: does the run holding the lock have that mode? Claude Code only.
# limit_hit: if the usage limit has stopped that run, REPLY = when, in local time.
lock_ids() {
  [ -f "$BMU_HOME/run.lock/owner" ] && sed -n '3,$p' "$BMU_HOME/run.lock/owner"
}
until_limit_run() {
  local sid
  [ "$BMU_HOST" = claude-code ] || return 1
  for sid in $(lock_ids); do
    valid_session "$sid" || continue
    grep -qx 'mode until-limit' "$BMU_HOME/active/$sid" 2>/dev/null && return 0
  done
  return 1
}
limit_hit() {
  local sid
  REPLY=""
  for sid in $(lock_ids); do
    valid_session "$sid" || continue
    if [ -f "$BMU_HOME/limit-hit/$sid" ]; then
      REPLY=$(sed -n '2p' "$BMU_HOME/limit-hit/$sid")
      REPLY=${REPLY:-an unrecorded time}
      return 0
    fi
  done
  return 1
}
