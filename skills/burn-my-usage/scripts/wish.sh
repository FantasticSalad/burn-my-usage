#!/usr/bin/env bash
# Adds one line to the wishlist in the burn home: the "wish" mode, for "wishlist X".
#   bash wish.sh "<repo>: <what to do>. Done when <how a run will know>."
# The text becomes one unticked item at the end of wishlist.md, which setup's template ends
# with its "Items" heading. Line breaks and tabs become spaces, and a checkbox the caller
# wrote is dropped: the script writes its own. Prints ADDED=<the line> and WISHLIST=<file>.
# Exit 2: no text. Exit 3 (prints NO_CONFIG): no burn home yet, so setup comes first; nothing
# is created. It never starts a run, and changes nothing but wishlist.md.
set -eu
. "$(dirname "$0")/lib.sh"

text=$(printf '%s' "$*" | tr '\r\n\t' '   ' | sed 's/  */ /g; s/^ //; s/ $//')
text=$(printf '%s' "$text" | sed 's/^[-*+] \[[ xX]\] //; s/^[-*+] //')
if [ -z "$text" ]; then
  echo 'ERROR: nothing to add. Usage: wish.sh "<repo>: <what to do>. Done when <...>."' >&2
  exit 2
fi
if [ ! -f "$BMU_HOME/config.md" ]; then
  echo NO_CONFIG
  echo "No burn home at $(native_path "$BMU_HOME") yet: run /burn-my-usage setup first." >&2
  exit 3
fi

list="$BMU_HOME/wishlist.md"
[ -f "$list" ] || cp "$(dirname "$0")/../templates/wishlist.md" "$list"
# Start the item on a line of its own when the file doesn't end with a line break.
if [ -s "$list" ] && [ -n "$(tail -c 1 "$list")" ]; then printf '\n' >>"$list"; fi
printf -- '- [ ] %s\n' "$text" >>"$list"
echo "ADDED=- [ ] $text"
echo "WISHLIST=$(native_path "$list")"
