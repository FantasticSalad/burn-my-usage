#!/usr/bin/env bash
# BURN THE WEEK: burn runs one after another until the weekly limit is used up. This is the watcher.
# It starts a run in a session with no window, waits out each 5-hour limit, and carries the same
# session on if it drops.
#   bash week.sh status        is one going, what it's doing and how the last one ended
#   bash week.sh stop          the run finishes the item in hand, then nothing more starts
#   bash week.sh stop --now    end the session at once. Its work stays in its worktree
#   bash week.sh watch <id>    the watcher. Only burn-week.sh starts it, once the user has typed the
#                              phrase and then the confirmation
#
# It ends by itself when the weekly limit is used up or resets, when a run has nothing left to do,
# after three sessions in a row that end early, or if it can't tell that the work is inside the
# plan: paid extra usage switched on, a session that pays by API key, or no usage figures at all.
# A session never outlives it: if the watcher is killed, a second process ends the session.
#
# From a session's output it keeps the usage figures and nothing said. State is in <burn home>/week:
#   on        when it was confirmed, and this watcher's id. Gone: the watcher stops
#   beat      its last sign of life, and its pid  session  the session it's running
#   until     when the weekly limit resets        over     why the run has to wrap up
#   log       what the watcher did                ended    how the last one ended
set -u
. "$(dirname "$0")/lib.sh"
wk="$BMU_HOME/week"
claude=${BMU_CLAUDE:-claude}
tick=${BMU_WEEK_TICK:-5}       # seconds between looks; the tests shorten it
minute=${BMU_WEEK_MINUTE:-60}  # so do they the waits
wrap=${BMU_WEEK_WRAP:-60}      # minutes a run gets to wrap up
short=${BMU_WEEK_SHORT:-600}   # a session that ends in fewer seconds than this ended early
most=${BMU_WEEK_MOST:-100}     # sessions, at the most

now() { date +%s; }
clock() { date '+%Y-%m-%d %H:%M'; }
at() { date -d "@$1" '+%a %H:%M' 2>/dev/null || date -r "$1" '+%a %H:%M' 2>/dev/null || echo "$1"; }
log() { printf '%s  %s\n' "$(clock)" "$1" >>"$wk/log"; }
line() { [ -f "$1" ] && sed -n "${2:-1}p" "$1"; }
# Is the run holding the lock this watcher's own? Not once the user has taken it back (burn-week.sh).
held() { [ -n "$sid" ] && [ "$(line "$BMU_HOME/run.lock/owner" 2)" = "$sid" ] && [ "$(line "$wk/session")" = "$sid" ]; }
to_finish() { echo "Its last run was cut off with work in hand. To finish it: in $(native_path "${dir:-$(first_root)}"), claude --resume $sid, then say: finish the burn run"; }

first_root() {
  local r
  while IFS= read -r r || [ -n "$r" ]; do
    r=${r%%#*}; r=${r%$'\r'}; r=${r#"${r%%[![:space:]]*}"}; r=${r%"${r##*[![:space:]]}"}
    case "$r" in "~"/*) r=$HOME/${r#"~/"} ;; /* | [A-Za-z]:[\\/]*) ;; *) continue ;; esac
    [ -d "$r" ] && { printf '%s\n' "$r"; return 0; }
  done <"$BMU_HOME/roots.txt"
  return 1
}

new_session_id() {
  local h
  h=$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')
  [ "${#h}" = 32 ] || return 1
  printf '%s-%s-4%s-a%s-%s\n' "${h:0:8}" "${h:8:4}" "${h:13:3}" "${h:17:3}" "${h:20:12}"
}

# --- ending a session ----------------------------------------------------------------------

# week/pid holds its process id and, once it has opened, when it started (proc_mark). That is for whoever
# comes later. The watcher itself keeps the id in its, from a file of its own (mine): the user may delete the
# folder, or a later watcher may write week/pid, and it still has to end this session and no other.
its="" mine=""
process() { # REPLY = the process given, this watcher's session, or the one in the file
  REPLY=${1:-$its}
  [ -n "$REPLY" ] || REPLY=$(line "${mine:-$wk/pid}")
}
running() { # a process as above
  process "${1:-}"
  [ -n "$REPLY" ] && kill -0 "$REPLY" 2>/dev/null
}
forget() { # process: it is gone, and so may its files, but not another session's
  [ -z "$1" ] || [ "$(line "$wk/pid")" != "$1" ] || rm -f "$wk/pid" "$wk/events"
  [ -z "$mine" ] || rm -f "$mine"
  its=""
}

# Called again and again until it's gone, so the second call is the hard one. MSYS_NO_PATHCONV, or
# Git Bash turns taskkill's /T into a folder; written //T, it fails for a user who has it set.
end_session() { # a process as above
  local pid win
  process "${1:-}"
  pid=$REPLY
  [ -n "$pid" ] || return 0
  killed=$((${killed:-0} + 1))
  win=$(cat "/proc/$pid/winpid" 2>/dev/null)
  [ -z "$win" ] || MSYS_NO_PATHCONV=1 taskkill /T /F /PID "$win" >/dev/null 2>&1
  if [ "$killed" -gt 1 ]; then kill -9 "$pid" 2>/dev/null; elif [ -z "$win" ]; then kill "$pid" 2>/dev/null; fi
  return 0
}

# Ends it and sees it gone. False, and its files stay, if it's still there after ten tries. The process is
# settled at the start: week/pid may be another session's before this is done.
end_now() { # a process as above
  local pid=${1:-$its} tries=0
  killed=0
  # One that is only just starting may not have written its id yet.
  while [ -z "$pid" ] && [ "$tries" -lt 3 ]; do
    process
    pid=$REPLY
    [ -n "$pid" ] || { tries=$((tries + 1)); sleep 1; }
  done
  [ -n "$pid" ] || return 0
  tries=0
  while running "$pid"; do
    [ "$tries" -lt 10 ] || return 1
    tries=$((tries + 1))
    end_session "$pid"
    sleep 1
  done
  forget "$pid"
  return 0
}

# A session whose watcher is gone. The id may be some other program's by now, so the start has to match.
leftover() { # REPLY = its process
  local pid mark
  pid=$(line "$wk/pid")
  mark=$(line "$wk/pid" 2)
  [ -n "$pid" ] && [ -n "$mark" ] && running "$pid" && [ "$(proc_mark "$pid")" = "$mark" ] && REPLY=$pid
}

# --- status and stop -----------------------------------------------------------------------

week_alive() { # a watcher that is running and has shown a sign of life in the last five minutes
  local beat pid
  beat=$(line "$wk/beat")
  pid=$(line "$wk/beat" 2)
  [ -f "$wk/on" ] && [ -n "$beat" ] && [ $(($(now) - beat)) -lt 300 ] && kill -0 "${pid:-0}" 2>/dev/null
}

cmd_status() {
  if week_alive; then
    echo "WEEK=on"
    [ ! -s "$wk/until" ] || echo "WEEK_ENDS=$(at "$(line "$wk/until")"), when the weekly limit resets, or sooner"
    [ ! -s "$wk/over" ] || echo "WEEK_WRAPPING_UP=$(line "$wk/over")"
  elif [ -f "$wk/on" ]; then
    echo "WEEK=dropped"
    ! leftover || echo "Its last session is still going. /burn-my-usage stop ends it."
    echo "The watcher itself has stopped (the computer restarted, say). Type BURN THE WEEK to start it again."
  else
    echo "WEEK=off"
    [ ! -s "$wk/ended" ] || echo "WEEK_LAST=$(line "$wk/ended")"
  fi
  [ ! -s "$wk/log" ] || { echo "WEEK_LOG=$(native_path "$wk/log")"; tail -n 5 "$wk/log"; }
}

cmd_stop() {
  if ! week_alive; then
    if leftover; then
      if end_now "$REPLY"; then echo "ENDED: a session its watcher had left behind"; else echo "ERROR: its last session, process $(line "$wk/pid"), is still going and couldn't be ended" >&2; fi
    fi
    rm -f "$wk/on"
    sid=$(line "$wk/session")
    ! valid_session "$sid" || rm -f "$BMU_HOME/burn-it-all/$sid"
    echo "WEEK=off"
    ! held || to_finish
    return 0
  fi
  if [ "${1:-}" = --now ]; then
    echo now >"$wk/stop"
    echo "WEEK_STOPPING=now"
  else
    echo soon >"$wk/stop"
    echo "WEEK_STOPPING: the run finishes the item in hand and its report, within the hour. Nothing starts after it."
  fi
}

# --- reading a session's events ------------------------------------------------------------

jget() { # key, text -> REPLY: the first string, number or true/false under that key
  local re="\"$1\":(\"([^\"]*)\"|[0-9.]+|true|false)"
  REPLY=""
  [[ $2 =~ $re ]] || return 1
  REPLY=${BASH_REMATCH[2]:-${BASH_REMATCH[1]}}
}
window() { # name, event -> REPLY: "<percent used> <when it resets>"
  local re="\"$1\":\\{([^}]*)\\}" w u
  REPLY=""
  [[ $2 =~ $re ]] || return 1
  w=${BASH_REMATCH[1]}
  jget utilization "$w" || return 1
  u=$REPLY
  jget resetsAt "$w" || return 1
  REPLY="$(awk -v u="$u" 'BEGIN { p = u * 100; if (p > 100) p = 100; printf "%.4g", p }') $REPLY"
}

# The figures go where the status line would have put them, so usage.sh and the guard work as usual.
save_usage() {
  local t
  t=$(now)
  [ -n "$week_used" ] && [ "$week_resets" -gt "$t" ] || return 0
  {
    printf '{"provider":"claude-code","captured_at":%s,"rate_limits":{' "$t"
    [ -z "$five_used" ] || [ "$five_resets" -le "$t" ] ||
      printf '"five_hour":{"used_percentage":%s,"resets_at":%s},' "$five_used" "$five_resets"
    printf '"seven_day":{"used_percentage":%s,"resets_at":%s}}}\n' "$week_used" "$week_resets"
  } >"$wk/.usage" && mv -f "$wk/.usage" "$BMU_HOME/usage.json"
  saved=$t
}

on_limits() { # a rate_limit_event line
  local top=${1%%\"unifiedWindows\"*} paid
  seen=1
  jget overageStatus "$1"; paid=$REPLY
  jget isUsingOverage "$1"
  if [ "$REPLY" = true ]; then
    bad="it was using paid extra usage. Turn that off in claude.ai Settings > Usage first"
  elif [ "$paid" != rejected ]; then
    bad="paid extra usage isn't clearly off, so work past the limit could be billed. Turn it off in claude.ai Settings > Usage first"
  fi
  if window five_hour "$1"; then five_used=${REPLY% *} five_resets=${REPLY#* }; fi
  if window seven_day "$1"; then week_used=${REPLY% *} week_resets=${REPLY#* }; else bad=${bad:-"Claude Code didn't give a weekly figure"}; fi
  if [ -s "$wk/over" ] || [ -z "$week_used" ]; then
    : # wrapping up: the next week's reset is nothing to work towards
  elif [ -z "$until" ]; then
    until=$week_resets
    echo "$until" >"$wk/until"
    log "the weekly limit is ${week_used}% used and resets $(at "$until")"
  elif [ "$week_resets" -gt $((until + 3600)) ]; then
    over "the weekly limit reset"
  fi
  hit=""
  jget status "$top"
  if [ "$REPLY" = rejected ]; then
    jget rateLimitType "$top"; hit=${REPLY:-unknown}
    jget resetsAt "$top"; hit_resets=${REPLY:-0}
  fi
  save_usage
}

on_start() { # the session's opening line
  jget apiKeySource "$1"
  [ "$REPLY" = none ] || bad="its session pays by API key, not from your plan"
  jget permissionMode "$1"
  [ "$REPLY" = auto ] || bad=${bad:-"auto mode isn't available, and nobody is there to answer a prompt"}
  case "$1" in *'"burn-my-usage:burn-my-usage"'*) ;; *) bad=${bad:-"Burn My Usage isn't installed for sessions started in $dir"} ;; esac
}

# --- one session ---------------------------------------------------------------------------

over() { # why: the run in hand wraps up, and has an hour to do it
  [ ! -s "$wk/over" ] || return 0
  echo "$1" >"$wk/over"
  wrap_by=$(($(now) + wrap * minute))
  log "$1: the run is wrapping up"
}

housekeeping() { # false when this watcher has been replaced or switched off
  local t
  t=$(now)
  [ "$(line "$wk/on" 2)" = "$id" ] || return 1
  [ $((t - beaten)) -lt 20 ] || { printf '%s\n%s\n' "$t" "$$" >"$wk/beat"; beaten=$t; }
  case "$(line "$wk/stop")" in
    now) bad="you stopped it" ;;
    soon) over "you stopped it" ;;
  esac
  [ -z "$until" ] || [ "$t" -lt "$until" ] || over "the weekly limit reset"
  if [ -s "$wk/over" ] && [ "$t" -ge "$wrap_by" ]; then bad=$(line "$wk/over"); fi
  # The 5-hour window has reset: write the figures again without it, or usage.sh calls them old.
  if [ -n "$five_used" ] && [ "$five_resets" -le "$t" ] && [ "$saved" != 0 ] && [ "$saved" -lt "$five_resets" ]; then save_usage; fi
  return 0
}

learn() { # its = the session's process, as soon as it has written it down
  local i
  for ((i = 0; i < 15; i++)); do
    its=$(line "$mine")
    [ -z "$its" ] || return 0
    sleep 0.2 2>/dev/null || sleep 1
  done
}

session() { # the prompt, then claude's arguments for a new or a resumed session
  local prompt=$1 reader line read=0 t
  shift
  hit="" hit_resets=0 seen=0 opened=0 replied=0 code="" saved=0 killed=0
  week_used="" week_resets=0 five_used="" five_resets=0
  sessions=$((sessions + 1))
  began=$(now)
  wrap_by=$((began + wrap * minute))
  its="" mine="$wk/pid-$$"
  rm -f "$mine" "$wk/pid" "$wk/events"
  # The stop line is 100% for this session only, as if BURN IT ALL had been typed in it.
  mkdir -p "$BMU_HOME/burn-it-all" && echo "$began" >"$BMU_HOME/burn-it-all/$sid"
  # Only these lines are kept, and only while the session runs: the limits, that a reply came, how the
  # session opened, and its exit. sh writes its own process id and then becomes claude, so that is the
  # id to end it by. If it can't write it, or it is gone before it has been read, nothing starts. The marks of the session that started the watcher are dropped: this isn't one
  # of its commands.
  {
    cd "$dir" && env -u CLAUDECODE -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT \
      sh -c 'echo $$ >"$1" && echo $$ >"$2" && sleep 2 && [ -e "$1" ] && shift 2 && exec "$@"' _ "$mine" "$wk/pid" \
      "$claude" -p "$prompt" "$@" --permission-mode auto --add-dir "$(native_path "$BMU_HOME")" \
      --output-format stream-json --verbose </dev/null 2>"$wk/stderr"
    echo "EXIT $?"
  } | grep --line-buffered -oE '^(\{"type":"rate_limit_event".*|\{"type":"assistant"|\{"type":"system","subtype":"init".*|EXIT [0-9]+$)' >"$wk/events" &
  reader=$!
  # Should this watcher be killed, nothing would be checking what the session spends: end it too. Only
  # this session, which it looks at all along, so the number can't have become another program's.
  (
    while kill -0 "$$" 2>/dev/null; do
      if [ -z "$its" ]; then learn; else running "$its" || exit 0; sleep "$tick"; fi
    done
    [ -n "$its" ] || learn
    [ -z "$its" ] || end_now "$its"
  ) </dev/null >/dev/null 2>&1 3>&- &
  spare=$!
  learn
  while [ -z "$code" ]; do
    [ -n "$its" ] || its=$(line "$mine")
    kill -0 "$reader" 2>/dev/null || code=lost # and one last look, below, for what it had written
    [ "$read" = 0 ] || [ -e "$wk/events" ] || code=lost
    # A line still being written has no end yet, so read leaves it for the next look.
    while IFS= read -r line; do
      read=$((read + 1))
      case "$line" in
        EXIT*) code=${line#EXIT } ;;
        '{"type":"rate_limit_event"'*) on_limits "$line" ;;
        '{"type":"system"'*)
          [ "$opened" = 1 ] || [ -z "$its" ] || [ "$(line "$wk/pid")" != "$its" ] || proc_mark "$its" >>"$wk/pid"
          opened=1
          on_start "$line" ;;
        '{"type":"assistant"'*)
          # The figures are sent only when they change, so a reply means the last ones still hold.
          t=$(now)
          [ "$replied" != 0 ] || replied=$t
          if [ "$opened" = 0 ]; then bad=${bad:-"Claude Code didn't say how the session is paid for"}
          elif [ "$seen" = 1 ] && [ $((t - saved)) -ge "$minute" ]; then save_usage; fi ;;
      esac
    done < <(tail -n +$((read + 1)) "$wk/events" 2>/dev/null)
    # They come with the first reply or just after it, so they get a minute.
    if [ "$seen" = 0 ] && [ "$replied" != 0 ] && [ $(($(now) - replied)) -ge "$minute" ]; then
      bad=${bad:-"Claude Code didn't say how much of the limits is used"}
    fi
    # Nothing that can be read at all: after an update its output may look different, and then none of the
    # checks above would ever see anything.
    if [ "$seen$replied" = 00 ] && [ $(($(now) - began)) -ge $((10 * minute)) ]; then
      bad=${bad:-"for ten minutes Claude Code said nothing that this version can read, so its use of the plan can't be checked"}
    fi
    housekeeping || bad=replaced
    [ -z "$bad" ] || end_session
    [ "$bad" != replaced ] || break
    # Look often until they're here: the run needs them to start.
    if [ -z "$code" ]; then if [ "$seen" = 0 ]; then sleep 1; else sleep "$tick"; fi; fi
  done
  # Replaced, or its output was lost without word of its end: it may still be going.
  if [ "$bad" = replaced ] || [ "$code" = lost ]; then end_now || bad=${bad:-"its session's output was lost and it couldn't be ended"}; fi
  kill "$spare" 2>/dev/null
  spare=""
  running || forget "$its"
  # Should Claude Code not say it was refused, this session's last figures do.
  if [ -z "$hit" ] && [ "$code" != 0 ]; then
    if awk -v u="${week_used:-0}" 'BEGIN { exit !(u >= 99) }'; then hit=seven_day hit_resets=$week_resets
    elif awk -v u="${five_used:-0}" 'BEGIN { exit !(u >= 99) }'; then hit=five_hour hit_resets=$five_resets; fi
  fi
}

# --- the watcher ---------------------------------------------------------------------------

finish() { # why
  [ -z "$spare" ] || running || kill "$spare" 2>/dev/null
  log "ended: $1"
  printf '%s: %s\n' "$(clock)" "$1" >"$wk/ended"
  ! running || echo "Its last session is still going, as process $REPLY. /burn-my-usage stop tries again to end it." >>"$wk/ended"
  if held; then
    to_finish >>"$wk/ended"
    log "its last run was cut off with work in hand"
  else
    # Kept for a run that was cut off: a later BURN THE WEEK may carry on this one and no other,
    # and not once the user has gone back to it themselves (burn-week.sh).
    rm -f "$wk/session"
  fi
  [ -z "$sid" ] || rm -f "$BMU_HOME/burn-it-all/$sid"
  running || { rm -f "$wk/pid"; [ -z "$mine" ] || rm -f "$mine"; }
  rm -f "$wk/on" "$wk/over" "$wk/stop" "$wk/until" "$wk/beat" "$wk/stderr" "$wk/events"
  exit 0
}

# Wait in short steps, so a stop is noticed. False when the watcher should look again at once.
wait_until() { # when
  while [ "$(now)" -lt "$1" ]; do
    wrap_by=$(($(now) + wrap * minute)) # nothing is running, so there's nothing to cut short
    housekeeping || exit 0
    # Stopped means nothing more starts, not even to wrap up: finish says how to.
    [ ! -f "$wk/stop" ] || finish "you stopped it"
    [ -z "$bad" ] || finish "$bad"
    [ ! -s "$wk/over" ] || held || finish "$(line "$wk/over")"
    sleep "$tick"
  done
}

cmd_watch() {
  id=${1:-}
  [ -n "$id" ] && [ "$(line "$wk/on" 2)" = "$id" ] || { echo "ERROR: only the user starts this, by typing BURN THE WEEK" >&2; exit 2; }
  sid=$(line "$wk/session")
  valid_session "$sid" || sid=""
  spare="" bad="" until="" beaten=0 sessions=0 early=0 wraps=0 waiting=0 wrap_by=0 saved=0
  week_used="" week_resets=0 five_used="" five_resets=0
  local next=0 run long
  dir=$(first_root) || finish "no folder in roots.txt exists"
  trap 'end_now; finish "the watcher was told to end"' TERM INT
  wrap_by=$(($(now) + wrap * minute))
  housekeeping || exit 0
  log "started"
  # One whose watcher was killed may still be going. Two of the same would share a worktree.
  ! leftover || end_now "$REPLY" || finish "an earlier session is still going and couldn't be ended"
  rm -f "$wk/pid"
  while :; do
    wait_until "$next"
    wrap_by=$(($(now) + wrap * minute))
    housekeeping || exit 0
    [ ! -f "$wk/stop" ] || finish "you stopped it"
    [ -z "$bad" ] || finish "$bad"
    [ "$sessions" -lt "$most" ] || finish "it started $most sessions, which is more than a week needs"
    if [ -e "$BMU_HOME/run.lock" ] && ! held; then
      # The user's own run, or one of theirs that dropped. Never take it over.
      [ ! -s "$wk/over" ] || finish "$(line "$wk/over")"
      [ "$waiting" = 1 ] || log "waiting: another burn run is active"
      waiting=1 next=$(($(now) + 5 * minute))
      continue
    fi
    waiting=0
    if held; then
      # A run of an earlier watcher's that was cut off, by a restart for one, is carried on here too.
      if [ -s "$wk/over" ]; then
        # Whatever cut the last one short, there are two of these at most.
        [ "$wraps" -lt 2 ] || finish "$(line "$wk/over")"
        wraps=$((wraps + 1))
        log "carrying the session on, to wrap up"
        session "This BURN THE WEEK run is over: $(line "$wk/over"). Start nothing new. Save the item in hand as WIP on its branch, update its card, then finish the run (workflow section 7)." --resume "$sid"
      else
        log "carrying the session on"
        session "Your session stopped before the burn run finished, and the watcher has carried it on. Look at the queue and the worktree you had open, then carry on with the run from where it was." --resume "$sid"
      fi
    else
      [ ! -s "$wk/over" ] || finish "$(line "$wk/over")"
      [ -z "$sid" ] || rm -f "$BMU_HOME/burn-it-all/$sid"
      sid=$(new_session_id) || finish "couldn't make a session id"
      echo "$sid" >"$wk/session"
      log "starting a run"
      session "/burn-my-usage:burn-my-usage run" --session-id "$sid"
    fi

    # --- why did it end? ---
    long=$(($(now) - began))
    [ "$bad" != replaced ] || exit 0
    [ -z "$bad" ] || finish "$bad"
    run=""
    held || run=$(find "$BMU_HOME/runs" -maxdepth 1 -type d -name "*-$sid-*" 2>/dev/null | tail -n 1)
    # A run that had finished, with no more to do, has no need of the next window.
    if [ "$hit" = five_hour ] && { [ -z "$run" ] || [ -f "$run/more" ]; }; then
      next=$((hit_resets + minute))
      [ "$hit_resets" -gt "$(now)" ] || next=$(($(now) + 15 * minute))
      log "the 5-hour limit is used up. Carrying on after $(at "$next")"
    elif [ -n "$hit" ] && [ "$hit" != five_hour ]; then
      held || finish "the weekly limit is used up"
      over "the weekly limit is used up"
      [ "$wraps" -lt 2 ] || finish "$(line "$wk/over")"
      next=$((hit_resets + minute))
      [ "$hit_resets" -gt "$(now)" ] || next=$(($(now) + 15 * minute))
      # The wrap-up belongs after the reset, so the end of the week mustn't cut it short.
      until=""
      log "the weekly limit is used up with work in hand. One short session wraps up after $(at "$next")"
    elif [ -s "$wk/over" ]; then
      held && [ "$wraps" -lt 2 ] || finish "$(line "$wk/over")"
      next=$(($(now) + minute))
    elif ! held; then
      if [ -z "$run" ]; then
        early=$((early + 1))
        [ "$early" -lt 3 ] || finish "three sessions in a row couldn't start a run. $(tail -n 1 "$wk/stderr" 2>/dev/null | cut -c1-200)"
        log "the session ended without starting a run (exit $code)"
        next=$(($(now) + early * early * minute))
      elif awk -v u="${week_used:-0}" 'BEGIN { exit !(u >= 99) }'; then
        finish "the weekly limit is used up (${week_used}%)"
      elif [ -f "$run/more" ]; then
        # A run that says there's more but does little would go round and round.
        if [ "$long" -ge "$short" ]; then early=0; else early=$((early + 1)); fi
        log "the run finished with work left, ${week_used}% of the week used"
        [ "$early" -lt 3 ] || finish "three runs in a row ended within ten minutes, saying there was more to do"
        next=$(($(now) + minute))
      else
        finish "nothing left to do, with ${week_used}% of the week used"
      fi
    else
      # Dropped, or it stopped answering before the run was finished.
      if [ "$long" -ge "$short" ]; then early=0; else early=$((early + 1)); fi
      log "the session dropped (exit $code)"
      [ "$early" -lt 3 ] || finish "three sessions in a row dropped within ten minutes. $(tail -n 1 "$wk/stderr" 2>/dev/null | cut -c1-200)"
      next=$(($(now) + (1 + early * early) * minute))
    fi
  done
}

case "${1:-}" in
  status) cmd_status ;;
  stop) cmd_stop "${2:-}" ;;
  watch) cmd_watch "${2:-}" ;;
  *) echo "usage: week.sh status | stop [--now]" >&2; exit 2 ;;
esac
