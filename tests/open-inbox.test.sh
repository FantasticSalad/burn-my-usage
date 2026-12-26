#!/usr/bin/env bash
# open-inbox.sh: opens the user's inbox page, only when they asked for that, and nothing else.
# Every program it could start is a stand-in that writes down its words. No browser opens.
#   bash tests/open-inbox.test.sh
set -u
here=$(cd "$(dirname "$0")" && pwd)
script=${SCRIPT:-"$here/../skills/burn-my-usage/scripts/open-inbox.sh"}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export BURN_MY_USAGE_HOME="$tmp/home"
home=$BURN_MY_USAGE_HOME
unset SSH_CONNECTION SSH_TTY DISPLAY WAYLAND_DISPLAY MSYS_NO_PATHCONV MSYS2_ARG_CONV_EXCL CLAUDE_CODE_SESSION_ID
mkdir -p "$home" "$tmp/bin" "$tmp/wsl"
page=https://claude.ai/artifact/Synthetic-1

# $OPENED takes the program's name and one word a line, and for cmd.exe the two settings that decide
# whether Git Bash rewrites those words on the way to a Windows program.
for p in open cmd.exe xdg-open; do
  name=$p
  [ "$p" != cmd.exe ] || name='"$MSYS_NO_PATHCONV,$MSYS2_ARG_CONV_EXCL" cmd.exe'
  printf '#!/bin/sh\n{ echo %s; for w in "$@"; do echo "[$w]"; done; } >"$OPENED.part"\nmv "$OPENED.part" "$OPENED"\n' "$name" >"$tmp/bin/$p"
done
sed 's/echo xdg-open/echo wslview/' "$tmp/bin/xdg-open" >"$tmp/wsl/wslview"
printf '#!/bin/sh\necho "$SYSTEM"\n' >"$tmp/bin/uname"
chmod +x "$tmp/bin"/* "$tmp/wsl"/*
export OPENED="$tmp/opened"

pass=0 fail=0
# Sets said and opened. The program runs in the background, so wait for it when one was started.
run() { # system, extra folder on PATH or ""
  local t=0
  rm -f "$OPENED"
  said=$(SYSTEM=$1 PATH="${2:+$2:}$tmp/bin:$PATH" bash "$script" 2>&1)
  if [ "$said" = OPENED ]; then
    while [ ! -f "$OPENED" ] && [ "$t" -lt 50 ]; do sleep 0.1; t=$((t + 1)); done
  fi
  opened=$(tr '\n' ' ' 2>/dev/null <"$OPENED")
}
check() { # label, said, opened
  if [ "$said" = "$2" ] && [ "$opened" = "$3" ]; then pass=$((pass + 1)); else
    fail=$((fail + 1))
    printf 'FAIL %s\n  said: %s\n  opened: %s\n' "$1" "$said" "${opened:-nothing}"
  fi
}
config() { printf '%s\n' "$@" >"$home/config.md"; rm -f "$home/inbox-opened"; }

rm -f "$home/config.md"
run Darwin ""; check "no config: off" OFF ""
config "- inbox_page: $page"
run Darwin ""; check "no open_inbox line, as in a config from before it: off" OFF ""
config '- open_inbox: no' "- inbox_page: $page"
run Darwin ""; check "open_inbox: no" OFF ""
config '- open_inbox: YES please' "- inbox_page: $page"
run Darwin ""; check "anything but yes is off" OFF ""
config '- open_inbox: yes' '- inbox_page:      # none'
run Darwin ""; check "no page" NO_PAGE ""

config '- open_inbox: yes   # a comment' "- inbox_page: $page   # mine"
run Darwin ""; check "macOS" OPENED "open [$page] "
run Darwin ""; check "again straight after: once is enough" OPENED_LATELY ""
printf '%s\n' "$(($(date +%s) - 21000))" >"$home/inbox-opened"
run Darwin ""; check "again within six hours" OPENED_LATELY ""
printf '%s\n' "$(($(date +%s) - 21700))" >"$home/inbox-opened"
run Darwin ""; check "again after six hours" OPENED "open [$page] "
printf '%s\n' "$(($(date +%s) + 90000))" >"$home/inbox-opened"
run Darwin ""; check "a time in the future doesn't stop it" OPENED "open [$page] "
printf 'junk\n' >"$home/inbox-opened"
run Darwin ""; check "an unreadable time doesn't stop it" OPENED "open [$page] "

config '- open_inbox: yes' "- inbox_page: $page"
run Linux ""; check "Linux without a screen" NO_SCREEN ""
[ ! -e "$home/inbox-opened" ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL it notes an opening that didn't happen"; }
DISPLAY=:0 run Linux ""; check "Linux with a screen" OPENED "xdg-open [$page] "
config '- open_inbox: yes' "- inbox_page: $page"
run Linux "$tmp/wsl"; check "WSL" OPENED "wslview [$page] "
config '- open_inbox: yes' "- inbox_page: $page"
SSH_CONNECTION="1.2.3.4 5 6.7.8.9 22" run Darwin ""; check "over ssh" NO_SCREEN ""

# A run of BURN THE WEEK's has nobody at the keyboard. The user's own session beside it has.
mkdir -p "$home/week" "$home/run.lock"
: >"$home/week/on"
echo week-run >"$home/week/session"
printf 'run-lock\nweek-run\nweek-run\n' >"$home/run.lock/owner"
config '- open_inbox: yes' "- inbox_page: $page"
run Darwin ""; check "a week's run" NOBODY_THERE ""
CLAUDE_CODE_SESSION_ID=week-run run Darwin ""; check "a week's run that knows its name" NOBODY_THERE ""
CLAUDE_CODE_SESSION_ID=mine run Darwin ""; check "the user, in a session beside it" OPENED "open [$page] "
printf 'run-lock\nmine\nmine\n' >"$home/run.lock/owner"
config '- open_inbox: yes' "- inbox_page: $page"
run Darwin ""; check "the user's own run while a week waits" OPENED "open [$page] "
rm -r "$home/week" "$home/run.lock"

# Windows. The stand-in is a script, so Git Bash rewrites nothing on the way to it: these are the words
# as the script gives them, and with either setting on, cmd.exe gets them so.
config '- open_inbox: yes' "- inbox_page: $page"
run MINGW64_NT-10.0 ""; check "Windows" OPENED "1,* cmd.exe [/c] [start] [] [$page] "
config '- open_inbox: yes' "- inbox_page: $page"
MSYS_NO_PATHCONV='' MSYS2_ARG_CONV_EXCL=/x run MINGW64_NT-10.0 ""; check "Windows, with settings of the user's own" OPENED "1,* cmd.exe [/c] [start] [] [$page] "

# It opens a claude.ai page and nothing else, whatever config.md or the caller says.
for bad in http://claude.ai/artifact/x https://claude.ai.example.com/x https://example.com/claude.ai/x \
  'https://claude.ai/x&calc.exe' 'https://claude.ai/x y' 'https://claude.ai/$(id)' 'https://claude.ai/x"' \
  'https://claude.ai/%2e%2e' 'file:///etc/passwd' 'C:/Windows/System32/calc.exe' '-a Calculator' https://claude.ai/; do
  config '- open_inbox: yes' "- inbox_page: $bad"
  run Darwin ""; check "refuses $bad" BAD_PAGE ""
done
config '- open_inbox: yes' "- inbox_page: $page"
rm -f "$OPENED"
SYSTEM=Darwin PATH="$tmp/bin:$PATH" bash "$script" https://example.com/ >/dev/null 2>&1
t=0; while [ ! -f "$OPENED" ] && [ "$t" -lt 50 ]; do sleep 0.1; t=$((t + 1)); done
said=x opened=$(tr '\n' ' ' <"$OPENED"); check "a word from the caller changes nothing" x "open [$page] "

echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
