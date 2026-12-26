#!/usr/bin/env bash
# What a run may do with the user's own landing script (land_script in config.md): land the commit the
# user approved, and nothing else. A stand-in script and throwaway repositories with a real bare
# origin. A command is only run where the test says so ("for real"), and only if the guard allows it.
#   bash tests/land-script.test.sh
set -u
here=$(cd "$(dirname "$0")" && pwd)
guard=${GUARD:-"$here/../skills/burn-my-usage/scripts/guard.sh"}
native() { if command -v cygpath >/dev/null 2>&1; then cygpath -m "$1"; else printf '%s\n' "$1"; fi; }
unix=$(mktemp -d)
tmp=$(native "$unix") # Git Bash doesn't convert a path with an apostrophe in it for git
trap 'wait; rm -rf "$tmp"' EXIT
export BURN_MY_USAGE_HOME="$tmp/home"
home=$BURN_MY_USAGE_HOME
unset BMU_HOST
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com
sid=land-1
mkdir -p "$home/active" "$home/page-answers/$sid/answers" "$tmp/code" "$tmp/tools" "$tmp/q" "$tmp/forms" "$tmp/origins" "$tmp/scripts"
touch "$home/active/$sid"
# The guard, with a usage check that only says go. The real one takes as long as the rest of a call
# on Windows, and is asked once below.
cp "$here"/../skills/burn-my-usage/scripts/*.sh "$tmp/scripts/"
cp "$guard" "$tmp/scripts/guard.sh"
printf 'echo verdict=go\n' >"$tmp/scripts/usage.sh"
real_guard=$guard
guard=$tmp/scripts/guard.sh
code=$tmp/code
land=$tmp/tools/land.sh
windows=0
case "${OSTYPE:-}" in msys* | cygwin* | win*) windows=1 ;; esac
printf '%s\n' "$tmp/code" >"$home/roots.txt"
config() { printf 'push_branches: never\n%s\n' "$1" >"$home/config.md"; }

# The stand-in. resume, sync and finish do what setup.md asks of them.
cat >"$tmp/tools/land.sh" <<'EOF'
#!/usr/bin/env bash
set -eu
root=${0%/tools/*}/code
def() { git -C "$1" symbolic-ref --short refs/remotes/origin/HEAD | sed 's#^origin/##'; }
cmd=$1
shift
case "$cmd" in
  resume)
    wt="$root/wt-${2##*/}/$1"
    git -C "$root/$1" fetch -q origin
    git -C "$root/$1" worktree add -q "$wt" "$2"
    ;;
  sync)
    git -C "$1" fetch -q origin
    git -C "$1" merge -q --no-edit "origin/$(def "$1")"
    ;;
  finish)
    d=$(def "$1")
    bash "$0" sync "$1"
    c=$(git -C "$1" commit-tree 'HEAD^{tree}' -p "origin/$d" -p HEAD -m "${3:-landed}")
    git -C "$1" push -q origin "$c:refs/heads/$d"
    git -C "$1" fetch -q origin
    ;;
  *) exit 1 ;;
esac
EOF

g() { git -c init.defaultBranch=main -c core.autocrlf=false "$@"; }
# --- repositories ---
repo() { # name, default branch
  local r=$code/$1 b=$2
  g init -q --bare "$tmp/origins/$1.git"
  g -C "$tmp/origins/$1.git" symbolic-ref HEAD "refs/heads/$b"
  g init -q "$r"
  g -C "$r" symbolic-ref HEAD "refs/heads/$b"
  printf 'one\ntwo\nthree\n' >"$r/a.txt"
  g -C "$r" add a.txt
  g -C "$r" commit -q -m init
  g -C "$r" remote add origin "$tmp/origins/$1.git"
  g -C "$r" push -q origin "$b" 2>/dev/null
  g -C "$r" symbolic-ref refs/remotes/origin/HEAD "refs/remotes/origin/$b"
}
# REPLY = a commit whose tree is that of $2 with one file changed. Its parents are the rest.
make() { # repo, a commit, file, its text, parents...
  local r=$code/$1 from=$2 file=$3 text=$4 blob p args=()
  shift 4
  for p in "$@"; do args+=(-p "$p"); done
  blob=$(printf '%b' "$text" | g -C "$r" hash-object -w --stdin)
  REPLY=$(
    export GIT_INDEX_FILE="$tmp/index"
    rm -f "$tmp/index"
    g -C "$r" read-tree "$from"
    g -C "$r" update-index --add --cacheinfo "100644,$blob,$file"
    g -C "$r" commit-tree "$(g -C "$r" write-tree)" "${args[@]}" -m "$file"
  )
}
moved() { # repo, default branch, file, text: origin gains a commit, as another session would push it
  make "$1" "refs/remotes/origin/$2" "$3" "$4" "refs/remotes/origin/$2"
  g -C "$code/$1" push -q origin "$REPLY:refs/heads/$2"
}
# REPLY = the merge that sync makes of a commit and origin's main.
synced() { # commit, [what it merges]
  local onto=${2:-refs/remotes/origin/main}
  REPLY=$(g -C "$app" commit-tree "$(g -C "$app" merge-tree --write-tree "$1" "$onto" | head -n 1)" -p "$1" -p "$(g -C "$app" rev-parse "$onto")" -m sync)
}

# --- asking the guard: eight at a time, since a call costs up to a second on Windows ---
pass=0 fail=0 asked=0 judged=0 pids="" q=$tmp/q
want=() label=() note=""
nl='
'
esc() {
  local s=$1
  s=${s//\\/\\\\}
  s=${s//\"/\\\"}
  s=${s//$nl/\\n}
  s=${s//$'\t'/\\t}
  REPLY=$s
}
ask() { # expected (allow, deny, or text the refusal must hold), tool, command, [cwd]
  local c d
  esc "$3"; c=$REPLY
  esc "${4:-$app}"; d=$REPLY
  asked=$((asked + 1))
  want[asked]=$1
  label[asked]="[$2] $3${note:+ ($note)}"
  printf '{"session_id":"%s","cwd":"%s","hook_event_name":"PreToolUse","tool_name":"%s","tool_input":{"command":"%s"%s}}' "$sid" "$d" "$2" "$c" "${more:-}" >"$q/$asked.in"
  bash "$guard" <"$q/$asked.in" >"$q/$asked.out" 2>&1 &
  pids="$pids $!"
  [ $((asked - judged)) -lt 8 ] || settle
}
settle() {
  local out ok
  [ -z "$pids" ] || wait $pids
  pids=""
  while [ "$judged" -lt "$asked" ]; do
    judged=$((judged + 1))
    IFS= read -r -d '' out <"$q/$judged.out"
    ok=1
    case "${want[judged]}" in
      allow) [ -z "$out" ] || ok=0 ;;
      deny) [[ $out == *'"permissionDecision":"deny"'* ]] || ok=0 ;;
      *) [[ $out == *'"permissionDecision":"deny"'* && $out == *"${want[judged]}"* ]] || ok=0 ;;
    esac
    result "$ok" "[${want[judged]}] ${label[judged]}" "$out"
  done
}
result() { # 1 when it held, label, output
  if [ "$1" = 1 ]; then pass=$((pass + 1)); else fail=$((fail + 1)); printf 'FAIL %s\n  output: %s\n' "$2" "${3:-<none>}"; fi
}
sh_() { ask "$1" Bash "$2" "${3:-$app}"; } # expected, command, cwd
ps_() { ask "$1" PowerShell "$2" "${3:-$app}"; }
real() { # a command the guard has to allow, which is then run
  sh_ allow "$1"
  settle
  [ ! -s "$q/$judged.out" ] || return 0
  bash -c "$1" >"$tmp/out" 2>&1
  result $((! $?)) "for real: $1" "$(cat "$tmp/out")"
}
card() { # branch, tip, the box that is ticked, [repository]
  local m=' ' b=' '
  case "$3" in Merge) m=x ;; Bin) b=x ;; esac
  printf '### %s \302\267 `%s`\n<!-- id: br-x \302\267 kind: branch \302\267 tip: %s -->\n- [%s] **Merge**\n- [%s] Bin\n\n' "${4:-app}" "$1" "${2:0:7}" "$m" "$b"
}
inbox() { settle; printf '# Burn inbox\n\n## Review\n\n%s\n' "$1" >"$home/INBOX.md"; }

repo app main
repo old master
app=$code/app
# What start.sh writes in the marker when a run may land branches.
marked() {
  settle
  (
    . "$here/../skills/burn-my-usage/scripts/lib.sh"
    for r in "$code/app" "$code/old"; do printf 'repo %s\n' "$(repo_mark "$r")"; done
  ) >"$home/active/$sid"
}
marked
make app main b.txt 'approved\n' main
good=$REPLY
make app main c.txt 'not approved\n' main
evil=$REPLY
g -C "$app" branch -q burn/x "$good"
g -C "$app" branch -q burn/evil "$evil"
g -C "$app" branch -q other "$good"
wt=$code/wt-x/app
bad=$code/wt-evil/app
g -C "$app" worktree add -q "$wt" burn/x
g -C "$app" worktree add -q "$bad" burn/evil
g -C "$app" worktree add -q "$code/wt-other/app" other
# Quoted, since the temporary folder can have a space or an apostrophe in it.
L="\"$land\"" W="\"$wt\"" B="\"$bad\""
unapproved="isn't the commit the user approved"
alone='only command in the call'
only='only starts it as bash'
unclean="aren't committed"
bash_exe='bash' # in PowerShell
[ "$windows" = 0 ] || bash_exe='& "C:/Program Files/Git/bin/bash.exe"'

# --- with no land_script it is a script like any other ------------------------------------------------
config ''
sh_ allow "bash $L finish $B"
settle
config '- land_script:      # the full path of your own script'
sh_ allow "bash $L land $B"
settle
# However the line is written, and with the template's blank one still above it.
for c in "- land_script:   # a blank one$nl- land_script: $land" "land_script : $land" "$(printf '\r')$nl* Land_Script:$land"; do
  config "$c"
  note=${c%%"$land"*} sh_ 'four forms' "bash $L land $B"
  settle
done
printf '\357\273\277land_script: %s\n' "$land" >"$home/config.md"
note='after a byte order mark' sh_ 'four forms' "bash $L land $B"
settle
config "land_script: $land${nl}land_script: x.sh"
note='the first one counts' sh_ 'four forms' "bash $L land $B"
settle
config 'land_script: ~/tools/land.sh'
HOME=$tmp ask 'four forms' Bash "bash $L land $B"
settle
config "land_script: /opt/user's land.sh"
sh_ deny 'bash "/opt/user'\''s land.sh" land x'
settle
config "- land_script: \`$land\`   # mine"

inbox "$(card burn/x "$good" Merge; card burn/evil "$evil" Bin)"

# The forms don't depend on the commits made further down, so they are asked about meanwhile.
(
  q=$tmp/forms pass=0 fail=0 asked=0 judged=0

  # --- the four forms ---------------------------------------------------------------------------------
  sh_ allow "bash $L status"
  sh_ allow "bash $L resume app burn/2026-10-08-csv"
  sh_ allow "bash $L sync $B"
  sh_ allow "bash $L finish $W"
  sh_ allow "bash $L finish $W -m \"Don't quote (it): 50% done\" 2>&1"
  sh_ allow "cd \"$app\" && bash '${land/\'/\'\\\'\'}' status" "$wt" # refused below if the path has an apostrophe
  [[ $land != *\'* ]] || want[asked]=deny
  odd=//wt-x/. # in a variable: bash 3.2 keeps the backslashes of an escaped slash inside quotes
  sh_ allow "bash $L finish \"${wt/\/wt-x/$odd}\""
  sh_ "$unapproved" "bash $L finish $B"
  ps_ allow "$bash_exe $L status"
  ps_ allow "$bash_exe $L resume app burn/x"
  ps_ allow "$bash_exe $L sync $B"
  ps_ allow "$bash_exe $L finish $W -m \"Land burn/x\" 2>&1"
  ps_ "$unapproved" "$bash_exe $L finish $B"
  if [ "$windows" = 1 ]; then
    ps_ allow "$bash_exe \"${land//\//\\}\" finish \"${wt//\//\\}\""
    sh_ allow "bash \"${land//\//\\}\" finish \"$(cygpath -u "$wt")\""
  fi

  # --- anything else the script can do, and other words ----------------------------------------------------
  four='four forms'
  for c in land start park drop prune help '' --help "land $W" "park $W" "drop $W --mine" 'prune app burn/x' 'start app x' 'status --no-fetch' 'status x' \
    "finish $W --discard-ignored" "finish $W $B" "finish" "sync" "sync $W $B" "resume app" "resume app burn/x burn/y" "\"finish $wt\""; do
    sh_ "$four" "bash $L $c"
  done
  ask "$four" Monitor "bash $L land $B" "$app"
  for c in 'resume app main' 'resume app other' 'resume app burn/proof-x' 'resume app burn/' 'resume -x burn/x' 'resume ../app burn/x' 'resume app $B'; do
    sh_ 'resumes only a burn/ branch' "bash $L $c"
  done
  for c in '-F x' '-m "$X"' '-m $X' '-m "`date`"' "-m 'a'b" '-m ""' '-m --discard-ignored' "-m \$'x'"; do sh_ deny "bash $L finish $W $c"; done
  sh_ 'nothing but -m' "bash $L finish $W -m \"\$X\""
  sh_ 'nothing but -m' "bash $L finish $W --guard-go go"
  # PowerShell hands these to Git Bash as other words than it looks.
  for c in "-m 'say \"a\" b'" "-m Don't" "-m \"Don't\"" '-m "$x"' '-m "a*"' "-m 'a b\\'" "-m '{a,b}'" '-m a,b' '-m "a`"b"'; do ps_ deny "$bash_exe $L finish $W $c"; done
  full='worktree by its full path'
  for c in wt-x/app . '~/app' '"$W"' '$W' "\"$code/wt-evil/../wt-x/app\""; do sh_ "$full" "bash $L finish $c"; done
  sh_ deny "bash $L finish \"$code/w*/app\""
  sh_ deny "bash $L finish \"\$(pwd)\""
  sh_ "$full" "bash $L finish ../wt-x/app"
  sh_ "$full" "bash $L finish \"$code/wt-evil/../wt-x/app\""
  sh_ "$full" "bash $L sync \$W"
  ps_ deny "$bash_exe $L sync $code/wt-{x,evil}/app"
  if [ "$windows" = 1 ]; then sh_ "$full" "bash $L sync C:\\src\\app"; else sh_ "$full" "bash $L sync \"$code\\\\app\""; fi

  # --- only as bash <path> ..., alone in its call ----------------------------------------------------------
  sh_ "$alone" "bash $L finish $W; git status"
  sh_ "$alone" "git -C $W status && bash $L finish $W"
  sh_ "$alone" "bash $L finish $W | tail -5"
  sh_ "$alone" "bash $L status & bash $L status"
  sh_ "$alone" "echo y | bash $L finish $W"
  sh_ "$alone" "SESSION_ROOT=/tmp/x bash $L finish $W"
  sh_ "$alone" "timeout 600 bash $L finish $W"
  sh_ "$alone" "env -i bash $L finish $W"
  sh_ "$alone" "! bash $L finish $W"
  sh_ "$alone" "cd \"\$(bash $L finish $W)\""
  sh_ 'on one line' "bash $L finish \\
$W"
  ps_ 'on one line' "$bash_exe $L finish\`
$W"
  sh_ 'nothing is fed' "bash $L finish $W < answers.txt"
  sh_ 'nothing is fed' "bash $L finish $W <<'EOF'
yes
EOF"
  for c in "export X=1; bash $L finish $W" "S=$L; bash \$S finish $W" "S=$L bash x.sh" "eval \"bash '$land' status\"" "bash -c \"bash '$land' status\"" "sh $L status" "bash -x $L status" \
    "bash x.sh $L land $B" "source $L finish $W" ". $L status" "exec bash $L status" "$L status" "echo $W | xargs bash $L finish" "echo $L | xargs bash" "cat $L | bash -s land $B" "bash <$L" \
    "for f in $L; do bash \$f land; done" "if bash $L status; then ls; fi" "python3 -c \"import os; os.system('bash $land land x')\"" "node run.js $L" "cp $L x.sh" "sed -i s/a/b/ $L" \
    "find . -exec bash $L land {} ;" "git bisect run bash $L land $B" "git rebase -x \"bash '$land' land x\" main" "git -c core.pager=\"bash $land\" log" "GIT_EDITOR=\"bash $land land\" git commit" \
    "python3 - <<'EOF'
run('$land', 'land')
EOF" "bash <<'EOF'
bash $land status
EOF"; do
    sh_ deny "$c" "$bad"
  done
  sh_ "$only" "sh $L status"
  sh_ "$only" "nohup.exe $L status"
  for c in "\$s = $L; $bash_exe \$s land $B" "iex \"bash '$land' status\"" "cmd /c bash land.sh status" "Start-Process bash -ArgumentList $L,land" "\$env:SESSION_ROOT = 'x'; $bash_exe $L status" "pwsh -c \"bash '$land' status\"" "$bash_exe $L status | Out-Null" "Copy-Item $L x.sh"; do
    ps_ deny "$c"
  done
  # By its file name anywhere, and in other spellings of it. Only the script itself is started.
  sh_ 'by its full path' 'bash land.sh status' "$code"
  sh_ 'by its full path' "bash \"$code/land.sh\" status"
  sh_ 'by its full path' "bash \"$code/../tools/land.sh\" status"
  for c in 'bash ./LAND.SH land x' 'bash ./la"nd.s"h land x' 'bash ./la\nd.sh land x' 'bash "$D/land.sh" land x' 'bash ./land.sh. land x'; do sh_ deny "$c"; done
  sh_ deny 'bash ./la\
nd.sh land x'
  [ "$windows" = 0 ] || sh_ deny 'bash C:/tools/LAND~1.SH land x'
  ps_ deny "$bash_exe .\\la\`nd.sh land x"
  ps_ deny "$bash_exe ${L}land $B" # two words there
  sh_ allow 'bash ./reland.sh now && bash land.shx && npm run island.sh'
  # Reading it and committing a change to it stay possible.
  sh_ allow "cat $L | head -20"
  sh_ allow "grep -n finish $L; ls -l $L"
  sh_ allow 'git add land.sh && git commit -m "Fix land.sh"' "$wt"
  sh_ allow 'git -C . diff main -- tools/land.sh'
  sh_ "$only" "git show main:x.sh --out'put'=$L"
  ps_ allow "Get-Content $L"
  sh_ deny "cat x.sh > $L"
  # But not copying it to a name the guard doesn't know.
  copy='could be a copy of it'
  for c in "cat $L > x.sh" "cat $L >x.sh" "cat $L >>\"x y.sh\"" "git show main:tools/land.sh >x.sh" "head -99 $L 2>/dev/null >x.sh" "cat $L >&x.sh" "cat $L >&2x.sh"; do sh_ "$copy" "$c" "$wt"; done
  sh_ allow "grep -n finish $L 2>/dev/null"
  sh_ allow "grep -n finish $L 2> /dev/null; ls $L >&2"
  # What the guard saw holds only while nothing else happens in the worktree.
  wait_='wait for the landing script'
  for c in "bash $L finish $W &" "bash $L finish $W 2>&1 &" "bash $L sync $W &" "bash $L resume app burn/x & " "bash $L finish $W & # done" "(bash $L finish $W &)" "{ bash $L finish $W & }" "bash $L finish $W & cd sub" "bash $L finish $W | cd sub"; do sh_ "$wait_" "$c"; done
  ps_ "$wait_" "$bash_exe $L finish $W &"
  ask "$wait_" Monitor "bash $L finish $W" "$app"
  for c in ',"run_in_background":true' ', "run_in_background" : "true"'; do more=$c sh_ "$wait_" "bash $L finish $W"; done
  more=',"run_in_background":false' sh_ allow "bash $L finish $W -m \"run_in_background:true\""
  file_() { # expected, tool
    asked=$((asked + 1))
    want[asked]=$1
    label[asked]="[$2] land.sh"
    printf '{"session_id":"%s","cwd":"%s","tool_name":"%s","tool_input":{"file_path":"%s","old_string":"a","new_string":"b"}}' "$sid" "$app" "$2" "$land" | bash "$guard" >"$q/$asked.out" 2>&1
    settle
  }
  file_ allow Read
  file_ "run's own controls" Edit
  settle
  printf '%s %s\n' "$pass" "$fail" >"$tmp/forms/result"
) &
forms=$!

# --- which worktree --------------------------------------------------------------------------------------
linked="isn't a linked worktree on a burn/ branch"
mkdir "$wt/sub"
for c in "$app" "$code/wt-other/app" "$wt/sub" "$code/nope"; do sh_ "$linked" "bash $L finish \"$c\""; done
sh_ "$linked" "bash $L sync \"$app\""
g -C "$app" worktree add -q -b burn/proof-x "$code/wt-proof/app" "$good"
g -C "$app" worktree add -q --detach "$code/wt-none/app" "$good"
sh_ 'throwaway' "bash $L finish \"$code/wt-proof/app\""
sh_ "$linked" "bash $L finish \"$code/wt-none/app\""
# A checkout of its own is the user's, even on an approved branch.
g clone -q "$tmp/origins/app.git" "$code/own/app"
g -C "$code/own/app" fetch -q "$app" burn/x
g -C "$code/own/app" switch -q -c burn/x FETCH_HEAD
sh_ "$linked" "bash $L finish \"$code/own/app\""

# --- what would land -----------------------------------------------------------------------------------------
# Each case is a branch of its own, burn/k1 and so on, in a worktree of its own, so that they can be asked
# about together.
k=0 due=() notes=() cards=$(card burn/x "$good" Merge)$nl$nl
lands() { # what it shows, expected, the branch's commit, its card (as for burn/K)
  k=$((k + 1))
  notes[k]=$1
  due[k]=$2
  g -C "$app" worktree add -q -b "burn/k$k" "$code/k$k/app" "$3"
  cards=$cards${4//burn\/K/burn/k$k}$nl$nl
}
approve() { card burn/K "$1" Merge; }
answer() { # action, tip: the page's answer on the last branch
  printf '{\n  "action": "%s",\n  "branch": "burn/k%s",\n  "repo": "app",\n  "tip": "%s"\n}\n' "$1" "$k" "$2" >"$home/page-answers/$sid/answers/$k.json"
}
# Approved is one commit, on a card in INBOX.md or on the inbox page.
lands 'no card' "$unapproved" "$good" ''
lands 'another tip' "$unapproved" "$good" "$(approve "$evil")"
lands 'another box' "$unapproved" "$good" "$(card burn/K "$good" Bin)"
lands 'another branch' "$unapproved" "$good" "$(card burn/other "$good" Merge)"
lands 'another repository' "$unapproved" "$good" "$(card burn/K "$good" Merge old)"
lands 'reopened' "$unapproved" "$good" "$(approve "$good")$nl**Reopened:**$nl- [ ] **Merge**"
lands 'approved on the page' allow "$good" ''
answer merge "$good"
lands 'deferred on the page' "$unapproved" "$good" ''
answer defer "$good"
lands 'another tip on the page' "$unapproved" "$good" ''
answer merge "$evil"
lands 'an old read of the page' "$unapproved" "$good" ''
answer merge "$good"
touch -t 202610080000 "$home/page-answers/$sid/answers/$k.json"
yes=$(approve "$good")
# What isn't committed was never approved.
lands 'a new file' "$unclean" "$good" "$yes"
printf 'x\n' >"$code/k$k/app/new.txt"
lands 'a staged file' "$unclean" "$good" "$yes"
printf 'x\n' >"$code/k$k/app/new.txt"
g -C "$code/k$k/app" add new.txt
lands 'a changed file' "$unclean" "$good" "$yes"
printf 'x\n' >>"$code/k$k/app/a.txt"
lands 'a file git ignores' allow "$good" "$yes" # the script says what it does with those
printf 'x\n' >"$code/k$k/app/ignored.txt"
printf 'ignored.txt\n' >>"$app/.git/info/exclude"
# Nor was a commit made after it.
make app "$good" b.txt 'fixed\n' "$good"
fix=$REPLY
lands 'a fix' "$unapproved" "$fix" "$yes"
# A branch with no commit at all, and a card whose tip names nothing here.
lands 'no commit' 'no commit yet' "$good" "$(card burn/none 1234567 Merge)"
g -C "$code/k$k/app" symbolic-ref HEAD refs/heads/burn/none
g -C "$code/k$k/app" read-tree --empty
rm "$code/k$k/app/"*.txt
# A merge that sync made is as good, and so is one on top of it. What it holds has to be git's own work.
# Origin moves from here on, and the guard asks it where it is, so the forms have to be done by now.
wait "$forms"
read -r pass2 fail2 <"$tmp/forms/result"
moved app main d.txt 'from another session\n'
main1=$REPLY
synced "$good"
sync1=$REPLY
lands 'one sync' allow "$sync1" "$yes"
one=$k
lands 'one sync, approved on the page' allow "$sync1" ''
answer merge "$good"
moved app main a.txt 'one\ntwo\nthree\nfour\n'
main2=$REPLY
synced "$sync1"
sync2=$REPLY
lands 'two syncs' allow "$sync2" "$yes"
make app "$sync1" evil.txt 'slipped in\n' "$good" "$main1"
c=$REPLY
lands 'the right parents and one file more' "$unapproved" "$c" "$yes"
slip=$k
synced "$c"
lands 'a sync on top of that' "$unapproved" "$REPLY" "$yes"
synced "$fix"
lands 'a fix, then a sync' "$unapproved" "$REPLY" "$yes"
make app "$sync2" b.txt 'fixed\n' "$sync2"
lands 'a sync, then a fix' "$unapproved" "$REPLY" "$yes"
synced "$good" "$evil"
lands "git's own merge, but not of origin's main" "$unapproved" "$REPLY" "$yes"
make app "$sync2" a.txt 'one\ntwo\nthree\nfour\n' "$sync1" "$main2" "$evil"
lands 'a third parent' "$unapproved" "$REPLY" "$yes"
third=$k
c=$sync2
for i in 3 4 5; do synced "$c" "$main2"; c=$REPLY; done
lands 'five syncs' allow "$c" "$yes"
synced "$c" "$main2"
lands 'six' "$unapproved" "$REPLY" "$yes"
# A conflict the run resolved isn't what the user saw, whichever side it took.
make app main a.txt 'ONE\ntwo\nthree\n' main
clash=$REPLY
lands 'one that will clash' allow "$clash" "$(approve "$clash")"
moved app main a.txt 'uno\ntwo\nthree\nfour\n'
main3=$REPLY
make app "$main3" a.txt 'ONE\ntwo\nthree\nfour\n' "$clash" "$main3"
lands 'a conflict, resolved' "$unapproved" "$REPLY" "$(approve "$clash")"
# A branch stacked on another needs that one on origin's main first, not just on the local one.
make app "$evil" e.txt 'on top\n' "$evil"
stacked=$REPLY
lands 'stacked' 'Land burn/evil first' "$stacked" "$(approve "$stacked")"
top=$k
# Commits of the user's own that are only on the local main don't go up with it either.
make app main mine.txt 'mine\n' main
mine=$REPLY
make app "$mine" b.txt 'approved\n' "$mine"
c=$REPLY
lands 'on top of an unpushed commit' allow "$c" "$(approve "$c")" # the branch's own, as far as git can say
own=$k
inbox "$cards"
for ((i = 1; i <= k; i++)); do note=${notes[i]} sh_ "${due[i]}" "bash $L finish \"$code/k$i/app\""; done
ps_ allow "$bash_exe $L finish \"$code/k$one/app\""
settle
# git takes a tag before a branch of the same name, and a branch called origin/main before origin's main,
# so a script that says origin/main or burn/k1 would land what they name.
for c in refs/tags/origin/main refs/heads/origin/main refs/tags/main "refs/tags/burn/k$one" refs/origin/main "refs/burn/k$one"; do
  g -C "$app" update-ref "$c" "$evil"
  same="$c goes by the same name"
  case "$c" in */burn/k*) same=$linked ;; esac # git itself calls the branch heads/burn/k1 then
  note="with $c" sh_ "$same" "bash $L finish \"$code/k$one/app\""
  settle
  g -C "$app" update-ref -d "$c"
done
# A file in .git by that name comes before all of them. On Windows and macOS ORIGIN/main is origin/main.
mkdir "$app/.git/origin"
printf '%s\n' "$evil" >"$app/.git/origin/main"
note='a file called origin/main' sh_ 'something in this repository goes by the same name' "bash $L finish \"$code/k$one/app\""
settle
rm -r "$app/.git/origin"
g -C "$app" update-ref refs/tags/ORIGIN/main "$evil"
c=allow
[ ! -d "$app/.GIT" ] || c='goes by the same name' # capitals and small letters are one here
note='in capitals' sh_ "$c" "bash $L finish \"$code/k$one/app\""
settle
g -C "$app" update-ref -d refs/tags/ORIGIN/main
# The guard checks against this repository's copy of origin's main, which a run could have fetched from
# somewhere else. So it asks origin, for that one branch: git lists every name that ends like it.
fetched=$(g -C "$app" rev-parse refs/remotes/origin/main)
gone="isn't at"
g -C "$app" update-ref refs/remotes/origin/main "$main1"
note='origin has moved' sh_ "$gone" "bash $L finish \"$code/k$one/app\""
settle
synced "$fetched" "$evil"
c=$REPLY
g -C "$app" update-ref refs/remotes/origin/main "$c"
note='what origin never had' sh_ "$gone" "bash $L finish \"$code/k$one/app\""
settle
g -C "$app" push -q origin "$c:refs/heads/burn/refs/heads/main"
g -C "$app" update-ref refs/remotes/origin/main "$c"
note='what origin has under a longer name' sh_ "$gone" "bash $L finish \"$code/k$one/app\""
settle
g -C "$app" push -q origin --delete burn/refs/heads/main
g -C "$app" update-ref refs/remotes/origin/main "$fetched"
# Where git fetches from and pushes to are settings. Those the user had when the run began are theirs.
changed='settings or hooks have changed since'
mkdir "$tmp/other"
printf '[url "x"]\n\tinsteadOf = y\n' >"$tmp/other/.gitconfig"
HOME=$tmp/other note='other settings for all repositories' sh_ "$changed" "bash $L finish \"$code/k$one/app\""
settle
for c in hooks/post-merge info/attributes info/grafts; do
  mkdir -p "$app/.git/${c%/*}"
  printf '# x\n' >"$app/.git/$c"
  note="a new $c" sh_ "$changed" "bash $L finish \"$code/k$one/app\""
  settle
  rm "$app/.git/$c"
done
g -C "$app" config remote.origin.pushurl "$tmp/origins/app.git"
note='a push address set since' sh_ "$changed" "bash $L finish \"$code/k$one/app\""
marked
note='a push address of their own' sh_ allow "bash $L finish \"$code/k$one/app\""
g -C "$app" config "branch.burn/k$one.remote" origin # git push -u does that
g -C "$app" config lfs.repositoryformatversion 0
g -C "$app" config submodule.lib.url ../lib # git submodule update --init
note='what ordinary work sets' sh_ allow "bash $L finish \"$code/k$one/app\""
settle
g -C "$app" config branch.main.remote origin
g -C "$app" config branch.main.merge refs/heads/main
note='main follows origin' sh_ allow "bash $L finish \"$code/k$one/app\""
settle
for c in 'merge refs/heads/burn/evil' 'pushRemote elsewhere' 'mergeOptions --strategy=ours'; do
  g -C "$app" config "branch.main.${c% *}" "${c#* }"
  note="main has $c" sh_ 'follows something other' "bash $L finish \"$code/k$one/app\""
  settle
  g -C "$app" config --unset "branch.main.${c% *}"
done
c=$(g -C "$code/k$one/app" rev-parse --absolute-git-dir)
printf '[url "x"]\n\tinsteadOf = y\n' >"$c/config.worktree"
note='settings of the worktree' sh_ 'settings of its own' "bash $L finish \"$code/k$one/app\""
settle
rm "$c/config.worktree"
# A clone the run made has whatever settings it was given, and the same name on the user's card.
g clone -q -c "url.$tmp/origins/old.git.insteadOf=nothing" "$tmp/origins/app.git" "$code/new/app"
g -C "$code/new/app" fetch -q "$app" burn/x
g -C "$code/new/app" worktree add -q -b burn/x "$code/new/wt/app" FETCH_HEAD
note='a clone made since' sh_ "isn't one of the repositories" "bash $L finish \"$code/new/wt/app\""
settle
g -C "$app" config remote.origin.url "$tmp/origins/nowhere.git"
marked
note='origin is gone' sh_ "didn't say" "bash $L finish \"$code/k$one/app\""
settle
g -C "$app" config remote.origin.url "$tmp/origins/app.git"
marked
# An origin that never answers mustn't hold the call up until the hook itself is given up on.
mkdir "$tmp/slowgit"
printf '#!/usr/bin/env bash\ncase " $* " in *" ls-remote "*) sleep 30 ;; esac\nexec "%s" "$@"\n' "$(command -v git)" >"$tmp/slowgit/git"
chmod +x "$tmp/slowgit/git"
SECONDS=0
PATH="$unix/slowgit:$PATH" note='origin never answers' sh_ "didn't say in time" "bash $L finish \"$code/k$one/app\""
settle
result "$([ "$SECONDS" -lt 15 ] && echo 1)" 'the guard stops waiting for origin' "${SECONDS}s"
# A commit is judged as what it is, whatever this repository shows in its place.
c=$(g -C "$code/k$slip/app" rev-parse HEAD)
g -C "$app" replace "$c" "$sync1"
note='replaced by the merge it should be' sh_ "$unapproved" "bash $L finish \"$code/k$slip/app\""
settle
g -C "$app" replace -d "$c" >/dev/null
printf '%s %s %s\n' "$(g -C "$code/k$third/app" rev-parse HEAD)" "$sync1" "$main2" >"$app/.git/info/grafts"
note='its third parent grafted away' sh_ "$unapproved" "bash $L finish \"$code/k$third/app\""
settle
rm "$app/.git/info/grafts"
g -C "$app" worktree add -q -b burn/landed "$code/landed/app" refs/remotes/origin/main
note='landed already' sh_ 'already has' "bash $L finish \"$code/landed/app\""
settle
g -C "$app" merge -q --no-ff -m base burn/evil
g -C "$app" merge -q --no-ff -m mine "$mine"
note='base on the local main only' sh_ 'Land burn/evil first' "bash $L finish \"$code/k$top/app\""
note='now on the local main' sh_ 'commits of the local main' "bash $L finish \"$code/k$own/app\""
settle
g -C "$app" reset -q --hard "$main1"
# Once origin's main has them, they no longer count, though the local one is behind.
for c in "$evil" "$mine"; do
  synced refs/remotes/origin/main "$c"
  g -C "$app" push -q origin "$REPLY:refs/heads/main"
done
note='base on origin' sh_ allow "bash $L finish \"$code/k$top/app\""
note='pushed since' sh_ allow "bash $L finish \"$code/k$own/app\""
settle
synced "$stacked"
g -C "$code/k$top/app" reset -q --hard "$REPLY"
note='stacked, then a sync' sh_ allow "bash $L finish \"$code/k$top/app\""
# git before 2.38 can't make the merge without a work tree. It can still say what is approved as it is.
settle
mkdir "$tmp/oldgit"
printf '#!/usr/bin/env bash\ncase " $* " in *" --write-tree "*) echo usage >&2; exit 129 ;; esac\nexec "%s" "$@"\n' "$(command -v git)" >"$tmp/oldgit/git"
chmod +x "$tmp/oldgit/git"
path=$PATH
PATH="$unix/oldgit:$PATH"
note='old git' sh_ '2.38 or newer' "bash $L finish \"$code/k$one/app\""
note='old git' sh_ allow "bash $L finish $W"
settle
PATH=$path

# --- another default branch, none, and the run's usage ------------------------------------------------------------
old=$code/old
make old master b.txt 'approved\n' master
c=$REPLY
g -C "$old" worktree add -q -b burn/o "$code/wt o/old" "$c"
inbox "$(card burn/o "$c" Merge old)"
moved old master d.txt 'more\n'
g -C "$code/wt o/old" merge -q --no-edit origin/master
sh_ allow "bash $L finish \"$code/wt o/old\""
# That is another folder, though the guard splits a command at its spaces.
sh_ 'one space between words' "bash $L finish \"$code/wt  o/old\""
sh_ 'one space between words' "bash $L finish \"$code/wt$(printf '\t')o/old\""
settle
g -C "$old" symbolic-ref -d refs/remotes/origin/HEAD
g -C "$old" update-ref -d refs/remotes/origin/master
sh_ "can't find origin's default branch" "bash $L finish \"$code/wt o/old\""
settle
now=$(date +%s)
printf '{"captured_at":%s,"rate_limits":{"seven_day":{"used_percentage":95,"resets_at":%s}}}' "$now" "$((now + 86400))" >"$home/usage.json"
guard=$real_guard
sh_ 'below the stop line' "bash $L resume app burn/x"
sh_ 'below the stop line' "bash $L sync $W"
sh_ 'below the stop line' "bash $L finish $W"
sh_ allow "bash $L status"
settle
guard=$tmp/scripts/guard.sh

# --- for real: resume, sync, finish --------------------------------------------------------------------------------
make app refs/remotes/origin/main f.txt 'feature\n' refs/remotes/origin/main
f=$REPLY
g -C "$app" branch -q burn/f "$f"
inbox "$(card burn/f "$f" Merge)"
moved app main d.txt 'and again\n'
start=$(g -C "$app" rev-parse refs/remotes/origin/main)
real "bash $L resume app burn/f"
real "bash $L sync \"$code/wt-f/app\""
moved app main h.txt 'while the suites ran\n'
real "bash $L finish \"$code/wt-f/app\" -m 'Add the feature'"
new=$(g -C "$tmp/origins/app.git" rev-parse main)
result "$([ -n "$(g -C "$app" rev-list "$new" --not "$start" | grep "$f")" ] && echo 1)" 'the approved commit is on origin'
c=$(g -C "$app" rev-list --no-merges --format=%s "$new" --not "$start" | grep -v '^commit' | sort | tr '\n' ' ')
result "$([ "$c" = 'f.txt h.txt ' ] && echo 1)" 'and nothing else came with it' "$c"

settle
pass=$((pass + pass2)) fail=$((fail + fail2))
printf '%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" = 0 ]
