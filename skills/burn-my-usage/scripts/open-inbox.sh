#!/usr/bin/env bash
# Opens the user's inbox page in their browser, at a moment they are at the keyboard: they have just
# started a run, or asked for their inbox, and cards wait for an answer (inbox.md, "The inbox line").
#   bash open-inbox.sh
# Only with `open_inbox: yes` and an `inbox_page` in config.md, both the user's to set, and at most once
# in six hours, so runs close together don't pile up tabs. It opens that address and nothing else, and
# takes no address from its caller. Prints one of: OPENED, OPENED_LATELY, OFF, NO_PAGE, BAD_PAGE,
# NO_SCREEN, NOBODY_THERE. Always exits 0: a page that doesn't open never stops a run.
set -u
. "$(dirname "$0")/lib.sh"

say() { echo "$1"; exit 0; }

# A run that BURN THE WEEK's watcher started has no window and nobody at the keyboard. The user can ask for
# their inbox in another session meanwhile, and there it opens.
if week_run; then
  sid=$(head -n 1 "$BMU_HOME/week/session")
  [ "${CLAUDE_CODE_SESSION_ID:-$sid}" != "$sid" ] || say NOBODY_THERE
fi

[ "$(config_value open_inbox no)" = yes ] || say OFF
url=$(config_value inbox_page)
[ -n "$url" ] || say NO_PAGE
# A plain claude.ai address: nothing in it means anything to a shell, cmd.exe included.
re='^https://claude\.ai/[A-Za-z0-9/_-]+$'
[[ $url =~ $re ]] || say BAD_PAGE

stamp="$BMU_HOME/inbox-opened"
now=$(date +%s)
last=$(head -n 1 "$stamp" 2>/dev/null)
case "$last" in "" | *[!0-9]*) last=0 ;; esac
[ "$last" -gt "$now" ] || [ $((now - last)) -ge 21600 ] && last=0
[ "$last" = 0 ] || say OPENED_LATELY

# Over ssh the browser would open on a computer nobody is sitting at.
[ -z "${SSH_CONNECTION:-}${SSH_TTY:-}" ] || say NO_SCREEN
case "$(uname -s)" in
  Darwin) set -- open "$url" ;;
  MINGW* | MSYS* | CYGWIN*)
    # Git Bash turns a /c it hands to a Windows program into C:/, and //c into /c, unless one of these
    # is set. Set both, so that it doesn't matter what the user's environment says.
    export MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*'
    set -- cmd.exe /c start "" "$url"
    ;;
  *)
    if command -v wslview >/dev/null 2>&1; then
      set -- wslview "$url"
    elif [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
      set -- xdg-open "$url"
    else
      say NO_SCREEN
    fi
    ;;
esac
command -v "$1" >/dev/null 2>&1 || say NO_SCREEN
"$@" </dev/null >/dev/null 2>&1 &
printf '%s\n' "$now" >"$stamp"
say OPENED
