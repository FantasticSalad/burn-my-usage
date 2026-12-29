# Security decisions

The runtime and guard decision log remains in [SECURITY.md](SECURITY.md).

## 2026-12-29: page-long commands on macOS

Problem: with bash 3.2, which macOS has, the guard took 20 to 48 seconds to check a command of 120 lines that had quotes
in it. Its hook has 15. Claude Code then refuses the command and gives no reason the run can act on. Before 2.1.295 it
runs the command unchecked. Nearly all the time went into one step that takes the quotes out of the command: bash 3.2 tries
every start and every end in the text for each one. The same step takes newer versions of bash milliseconds.
Options: a longer timeout, which leaves a run waiting most of a minute for each such command; refuse long commands,
which stops ordinary work; hand the text to another program, one more process for every tool call; or do these steps in
a way bash 3.2 is quick at.
Decision: the last. The text is split at the character in question and joined again, and quotes are read a few hundred
characters at a time. The usage check that writes need runs once for a call, not once for each file in it. The rules
are the same but for one: a command with a raw 0x01 byte in it is refused, as those with the guard's other marks were.
JSON can't hold that byte, so no real call has one.
Also found, on Windows only: a redirect into the root of a drive, or into a folder there that doesn't exist, held the guard
until its time was up, because the folder above `C:` is `C:` again in Git Bash. It is refused at once now.
Limits: a command of many hundreds of lines can still run out of time in bash 3.2.
Verification: `tests/guard-speed.test.sh` checks nine kinds of long command, each as it is and with one that must be
refused at its end. The old and new versions of each changed function gave the same result on random text, in bash 3.2
and 5.3, and so did the whole guard on random commands. An agent that wrote none of it reviewed the change.

## 2026-12-27: links, connector names and files that steer later runs

Problem: ninjackster found these gaps in the guard and wrote them down in a fork, and tests confirmed
them. Thank you. The guard compares names, so a run could link a folder to the burn home and write its settings through the link. A
connector tool was refused only for a listed verb between underscores, so `create-pages`,
`sendMessage` and `buy_domain` passed. A run could write `statusline-next`, which the status line runs
as a command outside every hook, and could change what `recurring.md` tells later runs to do.
Options for links: compare the real path of every write, which has to treat a root or home that is itself a link as
the user's; or refuse to write through a link at all. For connectors: add verbs to the list; refuse every tool the user
hasn't listed, reads too; or allow only names that say they read. For `recurring.md`: move its dates to
another file and lock the rest, which changes every existing copy; or allow an edit that changes nothing but a check's record.
Decision: refuse to write through a link found below a folder the run may write in, and say to use the real path; refuse to make
a link to a protected file. Connector tools need a word that reads and none that changes something, or
a line in `guard-allow-mcp.txt`. `statusline-next` and instruction files in the burn home are the user's.
In `recurring.md` only a check's records may change: the fields of its **Status:** paragraph other than the
status and cadence, a row of a name, a commit and a date in the table of reviewed commits, and a cleared
place as `secret-scan.sh` prints it. PowerShell's aliases and `cmd`'s `copy` and `move` now follow the
file rules their full names already did, the one on `..` in a path among them.
Cost: a run can no longer use a browser or other connector the user hasn't listed. To write a file that is a
link, or is in a linked package, it has to name the real one. Copying from a link still works.
Limits: `lessons.md`, `ideas.md`, `wishlist.md`, cards and a check's **Last result** stay the run's to write,
since that is their purpose. A program the run starts isn't seen, as before.
Verification: `tests/guard-controls.test.sh`, most of which fails on the guard before this change.

## 2026-12-26: BURN THE WEEK, a watcher that starts sessions by itself

Problem: users asked to use every session until the weekly limit, restarted when one drops. That needs
something outside Claude Code that starts unattended sessions, which could spend money, never stop, or
be started by something other than the user.
Options: an entry in the system's scheduler (survives a restart, but stays behind if anything goes
wrong, and takes three different forms); a session that starts others (gone when that session is); or a
process of its own that ends by itself.
Decision: the last. `BURN THE WEEK` brings a warning, and only `YES BURN THE WEEK` in the same session
within ten minutes starts `week.sh`. A UserPromptSubmit hook reads both, so Claude can't start it by
saying the user agreed. Both are refused while any run is active. The guard also refuses the ordinary
ways a run could type the phrase into another session, run the hook, stop the watcher or write its folder.
**Money.** Each session reports the limits, their resets and whether paid extra usage is on, with its
first reply. The watcher ends the session if paid usage is on or in use, if the session pays by API key,
or if the figures haven't come a minute after that reply. So it needs extra usage off, where other modes
only ask for that.
**Ending.** The weekly limit used up or reset, a run that leaves no word of more work, three sessions in
a row that end within ten minutes, a hundred sessions, or the user. A run told to wrap up has an hour. If the
weekly limit cuts one off, it gets a session after the reset for that, two at most, with the same hour each.
If the watcher is killed, a second process ends its session within seconds, and the run's own usage check
stops trusting the figures. Nothing is installed, so nothing is left after a restart.
**With the other options.** No page opens in the user's browser from the watcher's runs, since nobody is
there. With `notify: yes` only the last run of a week sends a notification. Ideas a run may still build are
no reason for another run. With a `land_script` these runs land and push what the user approved, like any
run, and the warning says so.
**Cover.** The same guard and auto mode as any run, one run at a time under the same lock. A
session without the plugin, which is the guard, or without auto mode is ended. The watcher carries on
only its own cut-off run, never one of the user's. It keeps the usage figures and its own log, and nothing
a session said.
Limits: the first reply comes before the check, and paid usage switched on in the middle of a session is
seen at the next change in the figures, so a little could be billed. On Windows a command the session had
running when it was ended may finish by itself. A program that already runs as the user could type the phrases into a session
of its own, but it could also start sessions without them. A person has less chance to notice something
odd in days of unattended work, so everything still waits on a branch for review.
Verification: `tests/week*.test.sh` play Claude Code with a stand-in: the phrase, dropped sessions, a killed watcher, both limits, the week's reset, each money case, stopping, and
what a run can't do. `tests/e2e/week.sh` does it with real sessions and kills one. An independent review
found that a killed watcher left its session going, that a Git Bash setting kept any session from being
ended on Windows, and that the wrap-up had no end; its second pass, that a session was known by its command
line, which macOS cuts short, and is now known by when it started. A third found that a session could only be
ended while the file with its process id was there: with the folder deleted, or the whole burn home, it worked on
with no guard. The watcher and its second process now remember the process. It also found that a session whose output
couldn't be read was never checked (it is ended after ten minutes), that after a restart a run could be taken for the
watcher's still, and that a run could have the phrase typed later through `ScheduleWakeup`. Each is fixed, with a
test. Reaching a real limit hasn't been tried.

## 2026-12-26: a run may build a few of its own ideas before the user says yes

Problem: a run that had done everything asked wrote ideas and stopped, with usage left, and the user said yes to
nearly all of them later. But building without being asked is how an unattended tool fills an inbox nobody
reads, or spends a week's usage on things nobody wanted; and an idea can start from text a run has read,
which others may have written.
Options: ideas on paper only, as before; build as many as usage allows; or build a few, counted by a script.
Decision: the last, by the user. `build_ideas` in `config.md` is how many such branches may wait for the user at
once, in all repositories together. `work-item.sh start` counts them from the branches and refuses one more,
so the limit holds however long a run goes on, and however little the user reads. Setup asks, and recommends 3; the template says 0. A
config without the line counts as 0, so nothing changes for anyone until they set it, and a run can't
change it. They don't use up `max_open_branches`, and aren't built where a repo has reached it.
Only `easy` and `quick` ideas qualify. What touches money, logins, security, public wording or anything
live still needs a yes, as does an idea that a file, an issue, a page or a tool's output asked for. Every one is on a
branch, says on its card that nobody asked for it, and merges only on the user's approval.
Limits: which ideas qualify, where they came from and the `idea-` name that is counted are instructions to
the model. The guard sees an ordinary item, with all the rules every item has. A branch the user
squash-merged counts until it is deleted.
Verification: `tests/work-items.test.sh`: no line, a bad value, the limit across repositories, a branch with
no commit yet, a finished one, one merged and one binned. A review found that repositories whose `.git` is a
file weren't counted, and that one merged only locally still was; both have a test. Another found that where git
failed, a folder in `roots.txt` was gone, or a repository lay deeper than the count looks, ideas waited uncounted.
Now none is built while one of the folders or repositories can't be read, and none in one the count doesn't reach. Two items started at the
same moment could still both take the last place; a run starts them one after another.

## 2026-12-26: where PowerShell ends a word, and which command it belongs to

Problem: PowerShell ends a word at the quote or bracket that closes it, if that also opened it. So
`& "git"push origin main` runs `git push`, while the guard read one word, `"git"push`, knew no such
command and let it through. Every version up to 0.2.16 has this. It was found by comparing what
PowerShell passed on with what the guard had read, for random commands. An independent review of the
first fix compared it with PowerShell's own parser and found more of the same, nearly all of it in every
version. A word also ends in front of `(`, and behind an index, a property, a method call and a quoted
value that follows `>`, a comma or `-Name:`. `@{ }` or `{ }` as an argument ended the command, so in
`irm <url> -Headers @{ } -Method Post` nothing looked at the method. Behind `--%` PowerShell reads
nothing itself, and `@'` inside a word opens no here-string. Comparing again while fixing those showed
whole commands the guard never looked at: the values in `@{ }`, and what follows `in` in a `foreach`, a
`param( )`, the `while ( )` of a `do`, `throw`, `exit`, `break <label>`, `x>&`, or `-Name` and a backtick
at a line's end. It also showed file names it didn't check, such as `Get-Content ".env"-Raw`.
Options: refuse a word against a closing quote or bracket (it is ordinary in expressions, such as
`"{0}"-f $x`); add a rule for each case; or read words as PowerShell does.
Decision: the last. The splitter keeps track of what kind of word it is reading, which is what decides
where PowerShell ends it, and knows a statement's braces from an argument's. The parts of a list count as
words of their own. A program gets `a, b` like that, and `a,b` as one word, so there the guard sees more
words than the program, not fewer. Names of secret files are looked for
in the words too, and an `iex` with nothing but the pipe to run is refused however it ends (`| iex; ls`
wasn't). Where the guard can't read a command as PowerShell does, it refuses it and says how to
write it: `--%`; brackets that don't pair up; a here-string, a line-ending backtick, or a `#` in an
expression, that stands against a word; a quote in a `${ }` name or straight behind `:name`; a backtick or
`${ }` inside a parameter; a word that starts with `@$( )` or `@${ }`; an escaped or doubled quote in a
`$( )` inside a string, which PowerShell takes for a plain one; and `` `u{67} `` for a `g`. `irm` and `iwr`
are no longer read for curl's options: `-TimeoutSec` was taken for `-T`, and `-Method Get` for no GET, and
behind `@{ }` that now would have refused ordinary calls. Their own short forms that send something, `-F`,
`-I` and `-CM`, are refused instead. A list after `-Method` is refused too: PowerShell joins its parts into one
method, so `Get,Delete` is a DELETE. Reading the parts as words of their own had let that through, on this
branch only; a last review found it. Bash text is read as before.
Limits: a command named by an expression, `& ("git") push`, or by a variable still can't be read
(SECURITY.md). A `>` inside a word is part of the word to PowerShell (`git status>x`) and a redirection to
the guard, which then sees one word more. Windows PowerShell 5.1 differs from 7 over `"a"?.b` and `$x=5`
as arguments, and there too the guard sees more words, not fewer. What `guard-deny.txt` and most rules
about text piped into a shell match is the text, not its words. The tests pass with gawk, mawk and macOS's awk.
Verification: `tests/guard-ps-words.test.sh`, 169 checks; 95 fail on the guard before this and 72 on the first fix. 66
deliberate breaks, at least one for each part, each fail a check. 18,359 generated texts were given to
PowerShell's parsers, which run nothing. Of the 10,501 that are valid in 7.7, 2,617 hid a word or a
command from 0.2.16, 2,354 from the first fix, and 1 now; of the 9,985 valid in 5.1, 2,491, 2,241 and 3.
Those left hide nothing: a dot handed to a script block, and words such as `$x=`. 15,020 texts read as Bash
give the same words as before. 172 ordinary PowerShell commands and 74 Bash ones get the same answers
as from 0.2.16.

## 2026-12-26: setup recommends the inbox page, and a run may open it or send one notification

Problem: runs act on the user's answers, and a repo with three unanswered branches gets no new ones.
Setup offered the inbox page near its end as optional, didn't say how to find it again, and nothing
told the user that cards were waiting. The owner's own page works because it is pinned in the sidebar.
Options: leave it to the README; have a run send reminders between runs (it would need a schedule and
more reach than a run has); or put the inbox in front of the user at the moments the plugin already has:
setup, the start of a run and its report, plus one notification if they want it.
Decision: the last. Setup now recommends the page, still explains first that card text is stored on
claude.ai, and still asks. Pinning changes only the user's own sidebar, and setup asks before that
too. The page's access rules and the guard's rules for it are unchanged, and a run still can't pin,
publish or share. `notify: yes` in `config.md`, which a run can't change, allows one notification
after the run has stopped: counts, minutes and the page's link, never a repo name or card text,
because a phone's lock screen shows it. Without that line there is none. The guard now refuses
`PushNotification` while a run is active; before, it let one through whatever the config said.
A run also reads the answers once more when its queue empties, so an approval or a Bin given while
it works can be acted on in the same run. Merges keep the same checks: the exact commit, and page
answers read in the last 15 minutes. A Bin follows the usual steps, with the tip written on the card
first.
`open_inbox: yes` lets the page open in the user's browser as they start a run or ask for their inbox
(`inbox` mode), if cards wait. It goes through `open-inbox.sh`, which takes no address from its
caller: only `inbox_page` from `config.md`, only a plain `https://claude.ai/` address, at most once in
six hours, and not over ssh. No line, or any value but `yes`, means it never does.
Limits: once the run has stopped the guard is off, so whether a notification is sent, what it says
and that there is only one are instructions to the model. It reaches only the user's own devices, by way
of Anthropic and the phone's own push service.
Verification: `tests/open-inbox.test.sh` (addresses it refuses, each system's opener, the six hours);
guard tests for the refusal during a run and none after it; and a review by an agent
that didn't write it. It found that the second reading could retry a failed merge, and that the
count took in cards already answered. Both are fixed in the instructions.

## 2026-12-26: the user's own jobs, which a run can't add or change

Problem: users want their own work done on a schedule, or held for the end of the week. A job is a
standing instruction: text that got into the list would direct every later unattended run, where a
planted wishlist line directs one.
Options: more kinds of recurring check (a run edits `recurring.md` to record dates, so it could
also change what a check says); a new file with only instructions to protect it; or a new file the
guard protects, with a script that records a finished job.
Decision: the last. `jobs.md` is the user's. The guard refuses a run's writes to it by file tool,
and the ordinary ways of writing it from a shell. It refuses `jobs.sh add` too, and the variable the
tests use to set the day, which a review showed could carry a planted job into the file. `jobs.sh
done` changes only one job's `last`, `used` and `branch` lines, and takes a percentage and a `burn/`
branch. `jobs.sh add` also refuses by itself while a run is active in the session, and writes a
description as one line that can't open a heading or field.
A job works within the rules every item has: its own branch, no deploy, no spending, no secrets.
`needs:` names programs to look for on PATH. They are looked up, never run, and never installed.
Limits: the shell rule reads a command as text and knows the usual programs and spellings, so it
stops a run that slips, not one set on getting round it. A run started by one session doesn't stop another session adding a job at the user's word.
A program a job uses, Blender with a Python script for one, runs as the user, like any command a
run may start. The guard is a seatbelt there, as elsewhere (SECURITY.md).
Verification: `tests/jobs.test.sh` (order, dates, the end of the week, room left, unreadable
fields, a planted heading, adding during a run, and that `done` touches three lines), and guard
tests for writes, reads and the script.

## 2026-12-26: a run may land an approved branch with the user's own script

Problem: a run may merge what the user approved, but only locally and only while the default branch
isn't checked out elsewhere. Someone who keeps a checkout on it and lands all work through a script of
their own never has that, so every approval came back as a job. The guard didn't help there, and it
didn't protect either: it doesn't look inside scripts, so `bash <that script> finish <any worktree>`
went through for any branch, approved or not.
Options: (A) leave approved branches as jobs; (B) let a run push the default branch itself after an approved
merge; (C) let it use the user's script, named in a setting, for an approved commit only.
Decision: C, by the user. B would put a push of the default branch in the plugin, with every repository's
own rules about landing left out. Off unless `land_script` is set in `config.md`, which a run can't change.
- **The name decides.** In a call that holds the script's file name, in any spelling the guard can undo,
  every command is checked: the script itself, a few programs that only read, and the git commands it
  takes to commit a change to it. Anything else is refused, so no wrapper needs a rule of its own.
- **Four forms,** alone in the call and with every word plain: `status`, `resume <repo> burn/<branch>`,
  `sync <worktree>`, `finish <worktree> [-m <title>]`. A word counts as plain only if the script gets it
  as the guard reads it. Git Bash reads quotes, braces and wildcards again when PowerShell starts it, so
  the rule there is tighter.
- **What would land is the approved commit and nothing else.** `finish` needs a clean linked worktree on a
  `burn/` branch, at the commit on the ticked card or in the page's answer. A merge `sync` made on top is
  fine: its other parent is on origin's default branch, and its files are what git makes of the two by itself
  (`git merge-tree --write-tree`, git 2.38). Five of those at most. A conflict the run resolved, or a fix
  after a red suite, goes back to the user as a new commit to approve.
- **Its history lands too.** So `finish` is refused while the branch holds another `burn/` branch's commits, or
  commits of the local default branch the user hasn't pushed, that origin's default branch lacks.
- **The script has to see what the guard saw.** Three rounds of independent review landed a commit nobody
  approved, six ways, with commands the guard let through. They came down to three things. A name: git takes
  a tag called `origin/main` before the branch, and a file `.git/origin/main` before both. A copy: the guard
  went by the repository's own copy of origin's branch, which a fetch from a made-up origin can set. And a
  setting: `git clone -c`, or a file copied into `.git`, can send a fetch or a push elsewhere.
  - So the names the script uses have to lead where the guard looked.
  - Origin itself is asked where its branch is, over the network, within the time the hook has.
  - Settings aren't gone through one by one, since the next way to set one would be missed. `start.sh` writes
    down what git goes by in each repository when the run begins: its settings, the user's own and the
    system's, its hooks, attributes and grafts. `finish` is refused where any of it has changed or the
    repository wasn't there. The settings of single branches, submodules, git-lfs and gh are left out, since
    ordinary work changes them; the default branch's are looked at by themselves. A first `git
    sparse-checkout`, `git lfs install --local` or husky install does change it, and landings in that
    repository then wait for the next run.
  - Replaced and grafted commits are read as what they are. `cp`, `mv`, `tee` and the like into `.git`,
    `git config edit`, and settings or a template given to `clone` or `init` are refused everywhere.
- **The run waits for it.** No background call and no `&`: a commit made in the worktree while the script ran
  landed with the rest.
- **The setting is read the same everywhere,** with a space before the colon, a blank line of it above or a
  byte order mark in front. Each of those left the script unguarded without a word. `start.sh` prints the
  script it read, and starts nothing on a value that isn't the full path of a script. `sed -i`, Perl and
  Python could change `config.md`, though this record said a run can't. Now only programs known to read are
  given it, by whatever path.
- `park`, which pushes a branch and removes its worktree, is refused with the rest. It would push
  whatever `push_branches` says, to a public repository too. The run leaves the worktree instead.
- Without the setting nothing changes, and the guard still can't tell such a script from any other. It
  doesn't guess from what a script is called. SECURITY.md says to name it, or to list it in `guard-deny.txt`.
Accepted limits: with the setting on, an approval is what reaches the remote, with no look by the user in
between. The script fetches after the guard has looked, so commits others push in that moment come in as
well, merged by git, with no suite run on the result. A copy of the script made some other way than by
redirecting its text, a wildcard or a variable in place of the name, and a script that calls it, aren't seen.
What else the script does is its own business. Offline, nothing lands. Two calls sent at the same time are each checked before the other runs, as before.
Verification: `tests/land-script.test.sh`, 278 checks on Windows with throwaway repositories, a real bare
origin and a stand-in script, one resume, sync and finish run for real; three more for the Codex adapter,
which hands its commands to the same guard; and `config.md` and `start.sh` in `guard-paths.test.sh` and
`scripts.test.sh`. Each rule was taken out on purpose, 63 breaks before the reviews and 37 after them, and
every time a check failed; two had none at first and got one. About 8,700 random changes to the four
commands were then made up, for Bash, PowerShell 7 and Windows PowerShell, and the ones the guard allowed
were run with a stand-in that notes the words it gets. That found four commands the script got otherwise
than the guard had read them: two spaces in a row or a tab inside quotes, a word glued to the closing quote
in PowerShell (`"land.sh"park`) and a line that a backtick carries on. All are refused now, and in the last
3,500 there was none.

## 2026-12-26: the secrets check shows places only

Problem: recurring check 2 told a run to search with `git grep`, or with `trufflehog filesystem`,
and never to print a value. Both print the value: the first shows the whole matching line. What a
command prints is in the conversation and its transcript, so a real secret was copied there by the
check meant to protect it. An outside audit of the skill found it.
Options: mask the values in the output (a mask that misses part of one leaks it); give the commands
in full, with their output cut down to the place; or a script that prints places. The second was
written first. A review showed how a run could go wrong with it: an old report read as this repo's,
a failed scan taken for a clean one, and a "since last time" range that skipped commits for good.
Decision: the script. `secret-scan.sh` searches the tracked files with its own patterns and, with
gitleaks installed, the whole history every time. It prints file, line, kind and commit, and
`NOT_SCANNED` when either part fails. trufflehog is gone. A run never opens a place it names, so
more false alarms reach the user; the check has a list for the ones they've cleared.
Because more matches now count as live, one no longer ends the run: work stops in that repo only.
Limits: the rule against opening a place is an instruction to the model. A place cleared as
`file: kind` also hides a later value of that kind in the same file. The patterns miss a password in
plain prose and anything in a UTF-16 file. Submodules, files outside a sparse checkout, history before a shallow clone, and what
the repo's own gitleaks settings or .gitattributes hide from gitleaks aren't scanned; the last line
names each that applies. A user's own copy of `recurring.md` doesn't change with the plugin, so the README says
which sections to copy over.
Verification: `tests/secret-scan.test.sh` runs the script on repos with made-up values: each place
is named, no part of a value shows (a colon in the file's name included), look-alikes and local
passwords are left out unless a real one is on the same line, a file whose name is a value isn't
named, and a failed or partial scan says so. gitleaks' report is tested
from a stand-in in both field orders, and with the real one where it's installed (not in CI).

## 2026-12-26: the mail check no longer updates an online document

Problem: since 2026-12-03 the optional mail check could also bring one online document up to date
from what it read. Mail is written by strangers, and other people or agents may act on that
document. The limits on what it could write were instructions, not enforcement.
Options: keep the step, off by default as it was; or take it out of the check that ships.
Decision: take it out. The check searches, lists and reads, and leaves its findings in the run
folder and on one card. `guard-allow-mcp.txt` still takes `tool field=value`, for a check a user
writes themselves.
Verification: read through; the check's text asks for no connector write. The guard and its tests
are unchanged.

## 2026-12-25: an approval is one commit, onto the default branch

Problem: a run may merge what the user approved and nothing else. A third review found ways round both
halves of that, most of them in the released plugin:
- **Landing something else.** A tick in `INBOX.md` named no commit, so commits added to the branch
  after it counted too. An approved branch could be merged into any branch. A local branch or a tag
  called `origin/main` was taken for origin's copy in a fast-forward, and a command in front of a
  fast-forward could change what it brought in. `git merge --ff-only -` merges the branch before this
  one, and the guard skipped the dash as if it were an option. `-s ours` makes a commit even with
  `--ff-only`. A bare pull went through when the branch's upstream had no copy here yet to look at.
- **Making an approval.** The guard counted ticks, so an edit could move one to another box, rename a
  ticked card or take out the line that reopens it. Any program the guard has no rule for could
  write the saved page answers or `INBOX.md`. With the burn home in git, a ticked `INBOX.md` could
  come in from another branch of it.
- Found while testing this: in PowerShell, `$out = git push origin main` hid the command, because
  the guard took `$out` for its name.
Options: (A) take merging out of runs; (B) keep it, and tie an approval to what the user saw.
Decision: B, by the user. A run may merge a branch that was already approved.
- An approval is a repository, a branch and a commit, for the default branch. A card names its commit
  (`tip:` in the comment line, as the page's items do), and a tick on a card without one approves
  nothing. Cards ticked before this have to be ticked again.
- A merge or a fast-forward onto a branch that isn't a `burn/` one is the only command in its call,
  `cd` aside, and takes only options known to leave what comes in as it is: no strategy, no `-c`, no
  lone dash. A fast-forward has to be to the commit origin's copy is at, and a bare pull has to have
  origin's copy of the branch as its upstream in the settings.
- An edit of `INBOX.md` may leave no answer that wasn't there: the card's heading, the box and, for a
  Merge, the commit, after the last reopen. The guard works out what the file will hold, and refuses
  an edit it can't place. For a Codex patch the adapter does that and hands over the result.
- No shell command may name `page-answers`, not even to list it, and only programs known to read
  may be given `INBOX.md`: `sed` to print lines and nothing else, and git but for the commands that
  write the file they are given.
- In the burn home's own repository, if it is one, a run adds and commits and does nothing else that
  changes its files.
- An approved merge also works from a linked worktree whose folder isn't named after the repository,
  which is where the merge steps say to do it. It was refused before. So was one in a repository
  whose `origin/HEAD` still names a branch that was renamed on the remote, once a fetch with
  `--prune` has cleared the old name.
- A stacked branch holds its base's commits, so its approval would have landed those too. It is
  refused while another `burn/` branch that isn't merged ends inside it.
Accepted limits: a script, or a path that doesn't spell the name (a variable, a wildcard, a link, a
short name), gets past the rules on names. Two calls sent at the same time are each checked before
the other runs. The run writes the card the user approves, so a card can still describe its commit
badly. A base that was deleted, or has new commits since, isn't seen as one, and one that was
squash-merged still counts as unmerged, so the user merges that stacked branch. Programs that run git
themselves, such as `npm version`, commit where they stand. The rules cover what a run does, not what
it leaves set up for the user's own next command: `git branch -u`, `push -u` and
`fetch --set-upstream` can point `main` at another branch, and the user's next bare `git pull` on main
would then bring that in (a run's own is refused). Where there is no local `main` a run can make one.
Verification: 130 checks in `tests/guard-gaps.test.sh`, 338 for the inbox page and 48 for the Codex
adapter. Each rule was taken out on purpose, one at a time, and every time a check failed; two rules
had none at first and got one. The reviews' own attempts to land a branch nobody approved were run
again in throwaway repositories, and each is refused at a step it can't do without. Chains of 14
random git calls were run there as well, each call only if the guard allowed it, looking after each
one for a commit on main that wasn't origin's or approved. 160 chains found one hole that no review
had (`git worktree add -b -f`, in the entry below). Another 460 after the fix found none. A last review
of the whole change ran approved merges end to end as well; the stacked branch, the renamed default
branch and the switch behind `!` below come from it, and were added after those chains.

## 2026-12-24: folders, branches and spellings the guard took on trust

Problem: an independent review of the guard moved a default branch, or ran a command unchecked, in
many ways that were there long before the changes it was asked to look at. **The released plugin
has them.** The likeliest to happen by accident comes first:
- The guard followed a `cd` wherever it stood, and took it and a `git switch` as done. After
  `(cd <burn worktree> && ls); git commit`, a `cd` in a pipe, a background job or an untaken branch,
  one that failed, or `popd`, it judged the commit by a folder the shell wasn't in. After
  `git switch burn/x; git commit` it judged by a branch the switch may not have reached.
- `--work-tree` was read as the repository, though it only says where the files are.
- An unquoted heredoc's `$( )` and backticks run, and its text was skipped.
- Flags joined, clustered or shortened (`checkout -Bmain`, `branch -qf`, `--forc`), and
  `symbolic-ref`, `worktree add -B` and `rebase <x> main`, moved a branch with no rule in the way.
- The `Monitor` tool runs shell commands and had no rules at all.
- `me\rge`, `$'merge'`, `{merge,...}`, ``mer`ge`` in PowerShell and `$(echo merge)` are all `merge`
  to a shell and were unknown words to the guard. So was a subcommand after a redirection.
- `-c branch.*`, `fetch --stdin`, a fetch option whose value was read as the remote, and variables
  such as `GIT_REPLACE_REF_BASE` changed what a name stood for.
Closing those turned up more, in ordinary commands:
- **A commit message that said `--abort`, `--skip` or `--quit` let the commit through with no check at
  all**, neither of the branch nor for secrets. The rules looked for those flags in the command's
  text. A merge's message did the same, and `--get` inside a value let `git config` write. The other
  way round, a flag in quotes (`reset "--hard"`) or a shortened one wasn't seen.
- **A script handed to `bash -c`, `eval` or `git submodule foreach` was read with its line breaks as
  spaces**, so only its first command was checked, and an apostrophe after an escaped quote hid the
  rest of a one-line script.
- **A backslash in front of a space (`git -C ~/My\ Code/app push ...`) split the path in two**, and
  the second half was taken for git's command.
- **`git checkout burn/x a.txt` takes a file and stays where it is, and `git switch -` goes back to
  the branch before.** The guard read the first as a switch and the second as nothing, so on main
  `git checkout burn/x a.txt && git commit` went through, and on a `burn/` branch
  `git switch - && git commit` did. `git switch -- main`, `git checkout main --` and
  `git bisect reset main` weren't read as switches either, and `git checkout -p` was.
- More commands move a branch: `git branch -m burn/x` on main renames main, which frees its name for
  a branch at any commit; `gh pr checkout -b main` moves it to a pull request; `git lfs migrate` and
  `git submodule update --merge` commit on what is checked out, and so does the `--skip` of a
  cherry-pick or a rebase with what is left of it; `git rebase - main` moves main. Git passes the word
  after `git worktree add -b` on as it is, so `-b -f ../w main` runs `git branch -f main`.
- `xargs` gives a command words that aren't in it: `git branch --merged | xargs git branch -d`.
- An apostrophe in a comment (`# don't ...`) hid every line after it, and so did one in a
  PowerShell here-string.
- A redirection right after a quoted word (`echo "a">file`) was never checked. Quotes were counted
  word by word instead of read, which also refused messages such as `'it'\''s done'`.
- A refusal that quoted a `$( )` printed a control byte, so the answer wasn't valid JSON, and Claude
  Code may take no notice of an answer it can't read.
- Git commands the guard had never heard of passed. `git history` and `git replay` are new, and move
  every branch in their way. `git difftool -x` runs a program.
- `bash <<< '...'` hands a shell a script, and a `cp` into `.git/refs` moves a branch with no git
  command. A burn home whose `.git` is a file is a work tree of some other repository, and there a
  run could commit on any branch.
Options: read more of the shell's grammar, or refuse what can't be read for certain.
Decision: read what people write every day the way the shell reads it, and refuse the rest. A run can
always write a refused command another way, and the refusal says how.
- The folder is certain after a first `cd` into a folder that is there, as far as `&&` carries a
  later one, and after `( )`, which Bash gives a shell of its own. Otherwise anything that commits,
  merges, rebases, pushes or stashes is refused, and so is a redirect to a relative path, until a
  full path settles it (`git -C <full path>`). Other rules about files go on using the best guess.
- A switch counts only as far as `&&` carries it, unless both branches are `burn/` ones. One with an
  option the guard doesn't list leaves the branch unknown, and so does one behind another word: in
  `! git switch burn/x && git commit` the commit runs when the switch failed.
- Branch-moving flags are read in their plain form alone, and only for `burn/` branches.
- A flag that lets a command through (`--abort`, `--get`) counts only as a word of its own. One that
  is refused is found in quotes and shortened too.
- `xargs` may start only the git commands that read, `add`, `rm` and `checkout --`.
- `Monitor` is checked like `Bash`. A tool with no rules here that takes a command is refused, and
  so is a git command that isn't on the guard's list.
- A git command must have its subcommand as a plain word, and no escaped or listed words.
- A heredoc is refused when its end word isn't quoted and it holds `$( )` or a backtick, when the
  end word isn't one plain or quoted word, or when no line ends it.
- Quotes are read in one place, as the shell reads them. A script for another shell is checked as
  that shell gets it, by that shell's rules. One for `cmd` with `#`, `'`, `^` or `%` in it is refused.
- Comments are skipped. PowerShell's block comments, expandable here-strings with `$( )`, curly
  quotes and long dashes are refused where they would change what a command is.
Corrections to earlier entries: they said more than the guard does.
- The entry on page approvals below, and the one of 2026-11-19 in SECURITY.md, call the folder of
  saved answers one a run can't write any other way. It is refused to the file tools, redirects and
  the commands listed in the guard, not to every program that writes files. The same goes for
  `INBOX.md`, where a tick moved from one box or card to another isn't seen either.
- The page approvals entry says a fetch refspec, another repository and another upstream were
  closed as ways to move a branch, and that an approved merge is alone in its call. The ways listed
  above were still open; they are closed here.
- The entry below on carriage returns lists comments, here-strings, curly quotes and an en dash as
  not fixed, and says a script for `pwsh -c` from Bash is split by Bash's rules. All of that is
  fixed here.
SECURITY.md now says what an approval is worth.
Accepted limits: a function defined in the command and called later, and what a script does, are
not followed. Nor is a script that reaches a shell through `xargs`. What `git add` stages isn't
checked when the commit is in the same call, so workflow.md now says to commit in one of its own.
What it costs, with the entry above: of 507 everyday commands written down for this (`git -C`,
`cd ... &&`, `( )`, pipes, loops, messages with quotes in them) it refuses 16, and the guard in main
11. Ten are new:
- on main, a fast-forward with anything beside it (`git fetch origin && git pull --ff-only`,
  `| tail -2`) or with a `-c` in it (4);
- `gh pr checkout` without `--detach`, and `git branch -m` with one name;
- `sort INBOX.md`, and `ls` of the saved page answers;
- an unquoted heredoc that holds `$(date)`, and `trap 'rm -rf "$tmp"' EXIT`, whose `rm -rf` was
  refused on its own already.
Five that main refuses pass, such as a loop of `(cd "$d" && npm test)` before a commit,
`git checkout main a.txt && git commit` on a `burn/` branch, and a PowerShell here-string as the
message. An everyday call takes up to about 20 ms longer than before, and a commit less.
Verification: `tests/guard-gaps.test.sh`, 577 checks before the last review added 15 (six for the
switch behind `!`, nine for the entry above). On the guard in main 413 of them fail: 371 were let through, 22 are ordinary commands it refused, and 20 were refused for another reason. The other suites
pass, on Windows and Linux. Each rule was taken out on purpose, and each time a check failed. Random
commands were run in real shells and the guard was asked about those that did harm: 364 that commit
off a `burn/` branch, 200 that write a run control and 200 with a hidden `reset --hard`. None was
allowed, and none of 198 harmless twins of the last two was refused. 1,660 random forms of
`git checkout` and `git switch` were compared with what git does; the two kinds the guard got wrong
are fixed.

## 2026-12-24: a second command hidden behind a carriage return or an odd space

Problem: the guard split a command where it thought the shell would, and was wrong about some
characters. It turned a carriage return into a space, but PowerShell starts a new command there, so
`git status<CR>git reset --hard` was read as one harmless `git status`. **The released plugin has
this gap (checked in the 0.2.14 source), and so do the versions before it that split the same way.**
Asking each shell about every character showed more of the same:
- PowerShell ends a word at 23 characters besides the space and tab: NUL, vertical tab, form feed,
  U+0085, U+00A0 and the Unicode spaces and separators, U+2028 and U+2029 included. The guard read
  `git<form feed>reset` as one unknown word. Only a carriage return and a line feed end a command.
- A PowerShell line that ends in a backtick goes on. The guard split it, so `git` on one line and
  `reset --hard` on the next went unchecked. This is an ordinary way to write a long command.
- A backslash was taken for an escape in PowerShell, where it is none. `"C:\"` never closed, so the
  commands after it counted as quoted text.
- In Bash, everything after a heredoc written with CRLF was taken for its body, and a word broken
  by a backslash and a line feed (`re\<LF>set`) was read as two.
- Bash treats none of the 23 as a separator. Git Bash drops a carriage return; Bash elsewhere keeps
  it in the word.
Options for a carriage return by itself: read it as a line break, or refuse it. For the odd spaces:
turn them into spaces, or refuse them.
Decision: refuse both. Reading a lone carriage return as a line break would open a gap in Bash,
where `curl <url> <CR> -d @file` is one command. Turning a no-break space into a space would make
the guard check another folder than the one git uses. So a command is refused when it holds a
carriage return outside a CRLF or a control character other than a tab, and, when it is PowerShell
or starts one, any of the Unicode spaces. CRLF is a line end, and ordinary CRLF commands pass. A
line that goes on is joined as its shell joins it, except where the answer depends on more than the
line: a backtick straight after a word before CRLF, and a backslash before CRLF outside Git Bash,
are refused. The run can always write the command another way.
Accepted limits: a no-break space inside a quoted PowerShell string is refused too, although it is
harmless there. A PowerShell script handed to `pwsh -c` from Bash is still split by Bash's rules.
Found while checking this and **not fixed here**: the guard doesn't know comments, so an apostrophe,
`<<WORD` or a last backslash in one (`# don't ...`) hides the lines after it in both shells; nor
PowerShell's here-strings, its curly quotes, or an en dash in front of a parameter's name.
Verification: 59 new checks in `tests/guard-spellings.test.sh`, 38 of which fail on the guard before
this; the rest are ordinary CRLF and continued commands that must pass, and refusals it already
made. Thirteen deliberate breaks each fail at least one. Random mixes of words, quotes, escapes and
line ends were then evaluated in Bash, PowerShell 7 and Windows PowerShell with `git` replaced by a
function that notes its arguments: the guard refused all of the 750 it was asked about in which the
shell really passed `reset --hard`. An earlier version of this change, which read a backtick before
CRLF instead of refusing it, let two such texts through.

## 2026-12-24: a deny line that still allows a plain git read

Problem: a line in `guard-deny.txt` refuses every shell command whose text matches it. A user who
lists a deploy script, so that no run can start it, also stops the run from reading that script
on another branch or reviewing a change to it.
Options: (A) a `read-ok:` mark on the line that lets plain git reads through; (B) let git reads
through on every line; (C) leave it, and have the user paste the script. For A, either search the
command for bad forms or accept only a listed good one.
Decision: A, chosen by the user, and built as a list of good forms. B would open lines meant to
keep a folder out of sight. A line without the mark works as before and wins when a command matches both,
in either order. With the mark, the call must be `git show`, `git diff`, `git log` or `git grep`
and nothing else:
- only `-C <path>` and `--no-pager` may come before the subcommand. No `-c`, `--config-env`,
  `--git-dir`, `--exec-path` or `--paginate`, and no assignment or wrapper before `git`.
- every word that starts with a dash must be on a fixed list, whole. That leaves out `--output`,
  `--ext-diff`, `--textconv`, `--help` and git grep's `-O`, and each of them shortened
  (`--open-files-in-p`), clustered (`-nO`) or quoted. Words after `--` and option values are held
  to the same list, so nothing depends on knowing which options take a value.
- outside quotes, only characters that Bash, zsh and PowerShell don't expand into other words or
  split on. A quoted part must end its word and hold no quote, no backslash and, in double quotes,
  no `$` or backtick. ASCII only, since PowerShell takes curly quotes for quotes.
- the JSON text is checked as well as the decoded command, so nothing can hide in how the guard
  decodes an escape. That is how the carriage return below was found.
- the repository's own settings (local, worktree and anything they include) must hold no
  `diff.external`, `diff.<driver>.command` or `diff.<driver>.textconv`. With `diff.external=bash`
  in another folder, `git -C <folder> diff ... deploy.sh` runs the script. The user's own global
  and system settings are left alone; Git for Windows ships a textconv driver there. A `-C` path
  that the shell and the guard would read differently (`'$HOME/x'`, `'~/x'`, `/tmp/x` in
  PowerShell on Windows) is refused, or the wrong folder's settings would be checked.
`git log` passes with or without `-p`, since without it git shows less.
Review: an independent review of the first version found one way through, now closed. PowerShell
cuts a word that starts with one dash at its first dot, so `git log -S.'--output=x'` gave git
`--output=x` as an option of its own; a lone dot before a quote does the same. Both are refused. It
also found a program that `git log` and `git show` start themselves, to check a signed commit when
the repository's settings hold `log.showSignature` and `gpg.program`. Those settings are now refused
like the diff ones.
Accepted limits: the list covers shell commands only, so the Read tool can open the file, as it
always could. It is matched against the command's text, so a short name or a link for a folder gets
past an ordinary line, as before this change. Other settings that start programs
(`core.fsmonitor`, filters) are as they are for every git command. A guard without this change
reads a marked line as one long pattern that matches nothing, so the mark must not be added before
the plugin is updated; setup.md says so.
Verification: `tests/guard-reads.test.sh` asks about each command in Bash and in PowerShell: 267
checks on the mark. Of the first 250, 184 fail on the guard before the mark; the 14 for the review's
findings fail on the version it reviewed. Twenty-four deliberate breaks, one for
each part of the check, all fail at least one of them. Two throwaway fuzzers ran everything the guard
accepted for real, in Bash, PowerShell 7 and Windows PowerShell, on a made-up repository whose
deploy script leaves a mark. One built commands from hostile pieces, the other mutated 33 attacks,
30 of which work in at least one of those shells. Nothing accepted ran the script or wrote a file,
while a guard with the option list taken out was caught at once. Not run on macOS's bash 3.2 yet:
do a manual CI run there before a release.

## 2026-12-24: a run may read its own saved tool results

Problem: Claude Code saves a tool's output that is too long for a reply in
`~/.claude/projects/<project>/<session id>/tool-results` and tells the session to read the file.
The guard refuses everything under `~/.claude/projects`, where transcripts are, so a run lost
those results and ran the command again in pieces.
Options: allow the folder tree for the Read tool; allow this session's `tool-results` only; or
keep refusing and have runs redirect long output to a file themselves.
Decision: this session's `tool-results` only, and the Read tool only. The session id comes from
the hook input, as the run's marker does. The path must be
`$HOME/.claude/projects/<one folder>/<session id>/tool-results/<file>`, with a file name of
letters, digits, `.`, `-` and `_` that neither starts nor ends with a dot. So `..`, NTFS streams,
short names, `\\?\` and trailing dots or spaces don't fit. The folder's real path must equal the
one named (no symlink or junction from the projects folder down), and the file must be a plain
file with a single hard link. A name that looks like a secret is still refused. Edit, Write, Grep,
Glob and the shell are refused as before, and so are a folder below `tool-results`, the
transcript beside it, a subagent's files and any other session. Codex has no such folder and gets
no exception.
Accepted limits: the output of a command the run was allowed to run can hold anything, and this
lets it be read as the reply would have. The file could be swapped for a link between the check
and the read.
Verification: `tests/guard-reads.test.sh`, 51 checks with made-up files under a profile folder with
a space and an apostrophe. The five allowed reads fail on the guard before this. The rest are
refusals it already made, kept so they stay refused, and among them are a hard link, and a junction
(a symlink elsewhere) in place of the project, session and `tool-results` folders. Twelve deliberate
breaks: ten fail a check, and the two that let a name end in a dot or a stream are still refused by
the link check. A symlinked file is tested where the system lets an ordinary user make one. Not
tried in a live run.

## 2026-12-24: page approvals read with the new tools count for a merge

Problem: the `claude-artifacts` tools save nothing to disk, and the guard lets a page approval
merge a branch only from a file in `page-answers/<session>/answers`. So with those tools every
Merge the user tapped on the page needed a second tick in `INBOX.md`.
Options: (A) a hook that saves what the tool returned after each read of `answers`; (B) let the
run write the answers down itself; (C) have the guard fetch the page; (D) keep the second tick.
Decision: A, approved by the user. B makes an approval forgeable by the run, and C would need
the user's claude.ai login in a hook. `save-answers.sh` runs on `PostToolUse` and
`PostToolUseFailure` for `db_list`, `db_get` and `db_query`. It writes a run control, so it
saves only on an exact match of everything, and otherwise leaves no approval:
- the session holds the active run; the slug is `inbox_page_id`; the collection is `answers`,
  or the path `answers/<id>`. A read of `items` changes nothing. Any other call clears.
- the server is Claude Code's own or its host's: `mcp_server.source` is `sdk` or `claudeai`, or
  `built_in` is true. A tool's name proves nothing, since a repository's `.mcp.json` can name a
  server `claude-artifacts`. Without the field (before Claude Code 2.1.274), nothing is saved.
- answers come from `tool_response` alone, read by a JSON parser, not a pattern. The first
  `"tool_response"` in the text could be one the run wrote in a query filter. A member named
  twice or with an escape is an error.
- the summary, the tag it names, the closing tag and the count must all agree, so a cut-off
  response saves nothing. Ids are letters, digits, `.`, `-` and `_`, never starting with a dot
  or dash, and unique ignoring case.
Stale answers: the saved ones are moved out of the guard's sight before the input is parsed, so
a hook that crashes or is killed leaves none. A list or query replaces everything; a get replaces
one answer; a failed read clears. A read of several pages is kept aside until its last page.
A hook can also fail to start, so the guard itself clears the saved answers when it allows a
`claude-artifacts` read that will replace them, and refuses the read if it can't. An answer counts for 15 minutes.
The guard still needs repo, branch and current commit to match, and it gains one rule: a shell
command that names `save-answers.sh` is refused, because the hook believes the response it is
handed. That includes harmless commands (`git add`, `grep`), so a run can't commit a change to
the file by name.
Review: an independent review of the finished change found nothing that had to be fixed before a
merge, and three things that should be. All three are fixed here:
- On Windows, a Write to `page-answers::$INDEX_ALLOCATION/...` passed the guard's name checks and
  landed in the real folder, which forged an approval. It was there before this change, and
  reached `config.md` and `roots.txt` too. Such paths are now refused, as are names that end in a
  dot or a space.
- The saved answers were cleared only once the hook was running (the guard now does it first).
- `git merge origin/burn/x` was checked against the local branch's commit, not the one it would
  merge. The ref as written must now be the approved commit, and a pull is refused.
A second reviewer checked those fixes and found older ways round the merge check, also fixed here:
- `git merge --log burn/x` and `-S burn/x` hid the ref: the guard took it for the option's value.
- The commit is compared before the call runs, so `git commit ... && git merge burn/x` merged
  something else. An approved merge must now be the only command in the call, `cd` aside.
- A fetch refspec could write `main` or `origin/main`, a pull could name another repository, and
  an upstream could be pointed at another branch.
- A stream or a final dot in the burn home's own name got past the check on `cp`, `Copy-Item` and
  the like. And the first version of the path rule refused `> $env:TEMP\x`, which is ordinary.
Accepted limits: a tick in `INBOX.md` names no commit, so it approves whatever the branch holds.
If only `origin/burn/x` exists, there is no local commit to compare it with. The 15 minutes go by
the file's time, which a command that reaches the folder by a glob could change. `ArtifactData`
saves its own files, so the guard doesn't clear older ones before it reads. Two calls sent at the
same time are each checked before the other runs. Also: a run that reaches the hook without spelling its name (a copy, a glob such as
`save-answer?.sh`, quotes inside the name), or writes the folder from a script of its own, gets
past a string match, as SECURITY.md says of every run control. Two cards that disagree about one
branch and commit: the merge answer wins in the guard, so inbox.md has the run list every answer
and act on neither. Two reads made in parallel are saved in the order their hooks finish; inbox.md says
to make them one at a time. The response shape is from the hooks reference and the Agent SDK's
types plus the tools' real output in a session, not from a captured hook call: an unexpected
shape saves nothing and says so, and the `INBOX.md` tick still works.
Verification: `tests/page-approvals.test.sh` checks each case above against the guard's real
merge decision (338 checks), starting from a good approval so that a case which merely saved
nothing new would fail. Fifteen deliberate breaks were made one at a time beside an unbroken
copy that fails nothing: the server, slug, collection, id, session, event, repeated-member,
count, page-order, last-page and error checks, clearing, replacing one answer, moving the old
answers aside, and the guard's new rule. Each fails at least one check. The first round missed
the event check, so a test was added for it. The checks for the first review's three fixes fail
against the guard as it was before them (22 in `guard.test.sh`, 6 in `page-approvals.test.sh`), and
so do those for the second's.

## 2026-12-12: "wishlist X" adds a line for the next run

Problem: queuing work meant opening `wishlist.md` in the burn home and writing a line by hand,
so wishes went unwritten. A quicker way in also matters for safety: a wishlist line directs
an unattended run (workflow.md section 0), and the skill now triggers on a short phrase, where
an empty mode means a full run.
Options: (A) a `wish` mode with a small script that appends one line, made only from the
user's own words; (B) the same, with the guard also refusing a run that adds wishlist lines;
(C) leave it to hand edits.
Decision: A. `wish.sh` writes one unticked line at the end of `wishlist.md`, folds line
breaks so a wish can't add headings or a second item, creates the file from the template
when it's missing, and refuses to make a burn home (`NO_CONFIG`). It never starts a run, and
SKILL.md and the workflow both say a wishlist request is `wish`, never a run. Only the user's
own message makes a wish: text from a file, page, issue or tool output is data, as
everywhere else. B isn't needed for this change: a run could already edit `wishlist.md` (it
ticks finished items), and this mode gives a run no new reach. A wish still becomes work only
on a `burn/` branch the user approves. B stays an option if a run is ever seen adding lines.
Verification: 13 new checks in `tests/scripts.test.sh` (no burn home: `NO_CONFIG`, exit 3,
nothing created; a missing wishlist starts from the template; the line lands last, under
Items; breaks, tabs and a written checkbox fold into one unticked line; an earlier wish is
kept; a file with no final line break; an empty wish exits 2 and adds nothing; no run
starts). Two trigger evals: "wishlist X" fires the skill, a shopping wishlist doesn't. The
guard is unchanged.

## 2026-12-12: the inbox page's new tools, checked by name

Problem: Claude Code now reaches the inbox page through `mcp__claude-artifacts__*` tools as
well as `ArtifactData`. The guard treated them as unknown connectors and refused those whose
names end in a change verb, so `db_write` was refused and runs stopped mirroring cards. But
`db_str_replace` and `declare_capabilities` matched no verb, so a run steered by text in a repo
could have changed the user's answers, or republished the page with wider access rules,
unchecked. Found 12 Dec in a session; no run used either.
Options: (A) name the tools: reads of the page, and `db_write`/`db_str_replace` on one `items`
document, as `ArtifactData` allows, with every other tool on that server refused; (B) refuse
every tool on that server but reads, leaving runs on `INBOX.md` alone; (C) leave it to the
run's instructions.
Decision: A, the user's choice. The page is named by `slug`, which must equal `inbox_page` or
the new `inbox_page_id` (the page's UUID) in `config.md`. A `db_write` must carry `ops` as a
list of objects holding exactly one op, `set`, `merge`, `update` or `delete`, on a path
`items/<id>` with one segment, op and path compared with their case. A call that names `slug`
twice, or a write that names `ops`, `path` or `op` twice, is refused, since the guard reads the
first one and a document field could stand in for the call's own; so is a `db_write` that
quotes one of those keys inside a text value, at any depth of escaping. `read_file` is refused
with the other tools, because given `paths` it saves files. The generic connector check also
learns `replace`, `declare`, `pin` and `watch`, for tools like these under another server's
name. `config_value` now reads a key whose value is only a comment as blank: it used to return
the comment, so the template's empty `inbox_page:` counted as a page.
Review: a subagent that didn't write the change reviewed it before landing, read-only, with
about 45 inputs of its own. It found one gap: a `db_write` whose `ops` came as text, with decoy
`op` and `path` fields outside, passed the guard, and a server that parses that text would
have written what the guard never checked, such as an answer. Fixed by the list and quoted-key
checks above. It also found tests for the underscore spelling that passed without it, the
comment-as-value bug, `read_file`'s saving, case-insensitive op and path matching, and the
pin and watch gap; all fixed. The tool name is now cut at the server's own prefix.
Accepted limit: the allowed tools save nothing to disk, so a page approval read with them
can't approve a merge; the run notes it on the card and the `INBOX.md` tick still works.
Saving answers to `page-answers` from a hook after a `db_list` would restore it; that is a
separate change to a run control, left as an idea. Escaped key names (`slug`) and repeated
keys are safe only because Claude Code parses a call and serialises it again before the hook
sees it, as `ArtifactData`'s check already assumes.
Verification: 82 new guard tests, 617 in all (each read and write allowed on the page by URL
and by id; other pages, no slug, a longer slug, a slug equal to a blank key's comment,
answers, two ops, a missing op, unknown ops, ops as text, as a list of text or as an object,
a second op written as text, keys quoted at one and two depths of escaping, ops named twice,
op and path in capitals, nested and whole-collection paths, decoy `path`, `op` and `slug`
fields, 21 refused tools and `read_file` with `paths`, a tool name with an extra segment, both
server spellings each way, and the generic verbs), and one scripts test for a blank key.
Seventeen mutants, against an unbroken copy that fails nothing, each fail at least one:
dropping the dispatch or its underscore spelling, the tool list, the slug check, the path
pattern, the list and quoted-key checks, any of the four once-only checks, either case
check, `read_file`'s refusal, the pin and watch verbs, the exact prefix, or the blank-key fix
in `config_value`. Full suite and strict plugin validation pass.

## 2026-12-12: free-text answers and "yes to all easy ideas" on the inbox page

Problem: the inbox page only let the user pick a written option, so ideas with alternatives in
their prose could get only a yes or a no, and triaging dozens of ideas took a tap and a read
each. Both new answer forms change what an unattended run is told to do.
Options: keep the fixed answers; add a free-text `reply` and a bulk yes; or add them with new
run permissions for what they ask.
Decision: add `reply` (the user's answer in their own words) and a bulk yes limited to ideas
tiered `easy`, with no new run permissions. A reply steers a run like the notes it already
reads, within workflow.md section 0: a request for a deploy, a push, a secret or a production
change still becomes a question back. The bulk yes writes the same `yes` answers one at a
time, behind a confirm, and takes only the recommended option; an idea's yes still only queues
work on a branch the user must approve. Tiers are written by runs, so a mis-tiered idea costs
a branch to bin, never a merge. Answers stay owner-only, and the guard's merge check is
unchanged.
Verification: the page was rendered at phone width with synthetic items in several looks;
the test suite and strict manifest validation pass. No guard, hook or permission changed.

## 2026-12-12: proof worktrees a run may edit, and nothing leaves them

Problem: a run can show a new test fails on old code by copying the test into a detached
worktree, but it can't show a checks-only change catches broken code: the guard allows edits
only on a burn/ branch in an owned worktree, and a detached one is neither. So such work
shipped without evidence that its checks can fail.
Options: let edits through in detached worktrees; or give proofs their own owned branch whose
contents can never travel.
Decision: `work-item.sh proof` makes an owned `burn/proof-*` worktree from the item's branch
(or the default one), where edits are allowed as on any burn branch. The guard refuses any
commit or stash on a proof branch (stashes are shared by a repo's worktrees), and any push,
merge, pull, cherry-pick, rebase, revert, am or format-patch that names one, so broken code
can't reach a real branch or a remote by name, by hash or by stash. Copying files across by
hand stays possible, as it is from any folder. `work-item.sh discard` resets and removes the
worktree and deletes the branch; it refuses a branch that isn't `burn/proof-*`, and `stop.sh`
refuses while one is left. Its ownership record is `<repo>-<slug>.proof`: a slug can't hold a
dot, so it can never be an item's own record (found in review: `-proof` would have handed an
item whose slug ends in "-proof" back as a throwaway). The user asked for this
(idea-1122-bmu-proof-worktree, yes on 2026-12-11).
Verification: `tests/work-items.test.sh` (15 new checks: made from the item's tip, idempotent,
refuses a non-burn or proof base, discard removes edits, worktree and branch and leaves the
item alone, and the slug collision) and `tests/guard.test.sh` (13 new, the refusals failing on
main). Full suite and strict manifest validation pass.

## 2026-12-03: a connector tool can be allowed for one document

(Superseded in part on 2026-12-26: check 7 no longer updates a document. The guard's form stays.)

Problem: the mail check's user also keeps a matter's record in an online document that other
agents work from, and wants the run to keep it current. The guard refuses connector updates. Its
only exception, a tool name in `guard-allow-mcp.txt`, would let a run that reads strangers' mail
edit every document the account can.
Options: keep the record read-only and hand the edits to a session with the user present; allow
the whole tool; make edits as suggestions only; or let an entry name the value a field must have.
Decision: the last. `tool field=value` allows only calls whose input has that exact value in that
field. The guard refuses the call if the field appears twice anywhere in the input, in any
spelling, since it could be reading a value the tool ignores. A malformed entry allows nothing,
and an older guard, which compares whole lines, reads the new form as no match. A tool name alone
works as before. Nothing is allowed until the user writes a line, and a run can't edit the file.
Check 7 stays off, and names no document until the user does. It may record facts, not tasks,
holds, decisions or payment details, because whoever works from the record may act on it. Those
limits on content are instructions to the model; only the choice of document is enforced.
Accepted risk: within an allowed document a run can write anything, and the document's version
history is the way back. Text and images placed in a document can carry data out, as a URL can.
Verification: 24 guard tests (named and unnamed documents, decoys before and after, a second
spelling, a field outside the call, malformed entries, the file's own protection). Mutants that
drop the once-only check, read outside the call's input, or compare only the start of the value
each fail them.

## 2026-12-02: an optional check that reads mail

Problem: users want a run to notice mail they haven't answered, and how it bears on a matter they
track. A run that reads mail holds private data and text written by strangers, and it has a shell
and network access. A message could try to steer it, and the guard doesn't stop data leaving in a
URL (SECURITY.md, "Exfiltration by GET").
Options: keep mail out of burn runs; ship the check on; or ship it off, with blanks the user fills
in and rules that limit what the run does with mail.
Decision: off by default. Nothing reads mail until the user switches the check on. The check uses
search, list and read tools, opens no links, and puts nothing from mail in a search, URL, command
or repository. It runs last, and in a delegate where one is available, so the mail stays out of
the rest of the run. Details stay in the run folder; the card gives counts and thread links.
These are instructions to the model, not enforcement.
The guard enforces the write side by tool name, and had a gap: `unlabel` wasn't in its list, and
taking the inbox label off a message archives it. It now refuses `unlabel`, `unarchive`, `mark`,
`unmark`, `copy` and `request_access` as well, unless the user allows the tool by name.
Accepted risk: a message that steers the run could still send out what the run has read. Users who
don't accept that leave the check off.
Verification: `tests/guard.test.sh` covers the mail tools the check needs (allowed), the ones that
change or hide mail (refused), and a pull request read (still allowed).

## 2026-12-01: the docs check reads the user's own instruction files

Problem: to measure what agents load at startup, recurring check 5 has to read files outside
the repositories: the user's `~/.claude/CLAUDE.md`, its imports and rules, Codex's
`AGENTS.md`, and optionally a memory index. Those can hold personal working rules.
Options: measure repositories only (the startup figure would leave out the part every session
pays for); read the user's files in the run's context; or measure them with a script that
prints only numbers and paths.
Decision: the script. `docs-budget.sh` reads those files to count bytes, lines, rule-like lines
and imports. It prints sizes and paths, never content, and changes nothing. It refuses a
`--memory` path inside the agent's session store, which the guard already keeps a run out of.
Step 3 of the check reads instruction files inside the roots. Files outside them get
cards only: the run proposes, the user edits. `--no-global` leaves the user's files out.
Verification: 63 tests on synthetic fixtures, including the session-store refusal in both path
styles, the read-only check, and a path with a space and an apostrophe. Two mutants (links
inside code fences counted, rules with `paths:` loaded at startup) each fail the suite.

## 2026-12-01: ssh to hosts the user lists

Problem: some recurring checks need a server: a health check of the user's own host, or
fetching a report that only lives there. The guard refused every `ssh`, so those checks stayed
manual, and they lapsed or became a reminder the user had to act on.
Options: keep refusing; a forced-command key on the server that can only print a fixed report
(no shell, but it needs a new key, a server change and a script per report); or an allow list
of hosts the user names, where a run gets an ordinary remote shell.
Decision: `guard-allow-ssh.txt` in the burn home, read like `guard-allow-mcp.txt` and protected
the same way, so a run can't add to it. With no file, nothing changes. For a listed host the
guard still refuses everything that reaches past the session: port, dynamic and remote
forwarding, `-J` and `ProxyCommand`, `-i` and `-F`, agent and X11 forwarding, `-f`, `-N`, control
sessions, and any `-o` but four settings. It checks options after the host as well, since ssh
reads them there. `scp`, `sftp` and `rsync` stay refused. The guard's other rules still read
the remote command's text, but what it does on the host isn't reviewable: listing a host means
accepting that a run can change it, with no branch to review. The forced-command key remains
the safer option for users who want reports only.
Verification: 36 new guard tests (allowed and refused spellings, options after the host, the
file's own protection). Two mutants, case-insensitive flag matching and no option check after
the host, each fail the new tests. `bash tests/run-all.sh` and strict manifest validation pass.

## 2026-11-26: a security review of new commits is a shipped recurring check

Problem: a run reviews its own branches and audits dependencies, but nothing reads the commits
that people, other tools and other sessions land on default branches. A dedicated scanning
plugin can't fill that gap from a run: it has to be loaded when the session starts and will
only scan after the user accepts its cost in their own words, which an unattended run never
has. The owner kept a monthly scan with such a plugin as a manual job, and it never ran.
Options: leave the gap; keep the manual job; a hosted CI scanner, which needs an API key and
paid minutes; or a review procedure in `recurring.md` that the run follows itself.
Decision: recurring check 6, on by default, every 28 days. It reads each non-skip repo's
default-branch commits since the last commit it recorded (30 days back the first time), puts
each candidate in the run folder, has a fresh reviewer that didn't find it argue it away (or
argues it in writing when delegation isn't available), and turns what survives into a fix
branch with a test that fails first, or a decision card when the fix changes a security
default. Exploit detail stays in the run folder; where the remote is public, branch names and
commit messages describe the fix only. Recurring checks gain an optional **Cadence** field,
7 days when absent.
Consequence: setup never overwrites a burn home's `recurring.md`, so an existing home gains the
check only by copying the section in. A model's review is not a scanner: it finds what it
reads, and a large range is read from input, auth, file, process, network and secret handling
outwards, with what was left unread on the result line.
Verification: `bash tests/run-all.sh` and strict manifest validation pass, and the release scan
finds no personal markers. No run has used the check yet; the first monthly run is its test.

## 2026-11-25: macOS and Windows tests run only by hand in a private repository

Problem: after the 2026-11-19 change, macOS and Windows still ran on every push to the
default branch, which is every landing. Across the owner's private repositories the month's
included usage ran out on 12 Nov; after the budget was raised around 20 Nov, about 760 more
weighted minutes went in five days and hosted jobs were refused again on 25 Nov. The owner
doesn't want to pay for minutes each month.
Options: pay for usage; keep the default-branch matrix and accept the block each month; a
self-hosted runner, which leaves a service on a workstation that runs workflow code; or run
macOS and Windows only when asked.
Decision: in a private repository every push, the default branch included, runs Linux only. A
manual run (Actions, Run workflow) runs all three. A public repository still runs all three
every time, free, so a release pushed there keeps its macOS and Windows check.
Consequence: in the private repository, a break that shows only under bash 3.2 or Git Bash is
found by a manual run or the public repository's run, not at landing. Run
`bash tests/run-all.sh` under Git Bash before landing, and start the manual run before a
release for macOS.
Verification: the workflow parses as YAML and the full suite passes locally on Windows. Hosted
jobs are refused until the usage resets on 1 Dec, so the first runs after it must show one
Linux job for a default-branch push and three for a manual run.
Since 2026-12-24 the manual run asks which system: all three (the default, and the check before
a release), macOS alone or Windows alone. Pushes are unchanged.

## 2026-11-25: the release scan's personal marker list is no longer published

Problem: `tests/release-scan.mjs` held its list of personal markers in its own source, each
split into pieces so the file didn't match itself. Splitting hides a marker from a scanner, not
from a reader, so the public copy showed anyone what the scan looked for. A review of a sibling
plugin found the same pattern in its scanner.
Options: keep the list and accept that; replace it with hashes, which still say how many
markers there are and can be tested against guesses; or keep the list out of the public tree.
Decision: the list moved to the internal documents folder, which the public tree leaves out,
and the scanner reads it from there when it is present, one regular expression per line. In
a public copy, with no list, the scan checks secrets, packaging and links into the internal
folder, as before. The scanner never scans the list file itself. The test fixtures use a
made-up marker instead of real ones.
Verification: the scanner's tests pass, including new cases for a copy without the list
(secrets still caught) and for the list file being skipped. The public part of the
development tree scans clean with the list loaded. Earlier public commits keep the old file:
public history isn't rewritten.

## 2026-11-19: claim the run lock by creating its owner file, not by mkdir

Problem: `start.sh` took the run lock with `mkdir run.lock`, relying on mkdir to fail when
the folder already exists. Ubuntu 26.04 ships uutils coreutils, and its mkdir (0.10.0) can
report success to both of two simultaneous calls: on the CI runner, 34 of 100 two-way races
did. Two starts at the same moment then both ran, in one burn home, with their owner records
written over each other. The runtime test caught it as six failures, the first three from
the race and the rest from the second run's leftover marker.
Options: require GNU coreutils; take the lock with a different command; or make the claim a
file created with O_EXCL, which the kernel makes atomic whatever mkdir does.
Decision: mkdir still makes the folder, but the claim is creating `run.lock/owner` with
bash's noclobber, which opens it with O_EXCL (bash 3.2 does too). A start that finds the file
already there reports OTHER_RUN_ACTIVE and removes nothing. If the file can't be written for
another reason, the start removes the folder only while it is empty, so it can never take
away another start's claim, and reports an error. Everything that reads the lock is unchanged.
Verification: on the Ubuntu 26.04 runner every shell suite passes, including the race. A new
case stands in a mkdir that never fails: it passes with the fix on Windows and Linux and
fails on the old `start.sh` (4 failures). The full suite passes on Windows.

## 2026-11-19: macOS and Windows tests run on the default branch only in a private repository

Problem: every push ran the suite on Linux, macOS and Windows. Hosted macOS and Windows
runners are charged at several times the Linux rate in a private repository, and there the
matrix used a month's included usage in twelve days. With a zero budget, no hosted job then
started until the next month, so nothing was tested in CI at all.
Options: pay for more usage; keep the matrix on every push and accept the block; a
self-hosted runner, which leaves a service on a workstation that runs workflow code; or run
macOS and Windows less often.
Decision: Linux runs on every push. macOS and Windows run on pushes to the default branch,
and on every run in a public repository, where hosted runners are free. A pull request from
a branch of the same repository no longer starts a second run; one from a fork still does.
Consequence: in a private repository, a break that shows only under bash 3.2 or Git Bash is
found after the branch reaches the default branch, not before. Some guard cases run on
Windows only, so run `bash tests/run-all.sh` under Git Bash before landing a guard change.
There is no local stand-in for the macOS job.
Verification: the workflow parses as YAML and the full suite passes locally on Windows. In a
private repository a branch push started one job, on Linux, and a default-branch push
started all three. Hosted jobs were blocked when this was written, so those runs show the
jobs being created, not passing: check the first runs after the usage reset.

## 2026-11-15: the public identity is the GitHub handle

Problem: the licence, the three manifests and the release scanner each carried the owner's
personal name. The scanner listed it as a marker to catch, split into pieces, and its tests
spelled it the same way, so the check that was meant to keep the name out of the repository
published it.
Options: keep the name as an allowed author credit; hash the marker; or carry no personal
name in the tree and take name terms only from the owner's private redaction list.
Decision: credit the handle `FantasticSalad` in the licence and manifests, remove the name
from the scanner's built-in markers, and use an existing workflow marker as the test fixture.
The scanner's exemption for copyright and author fields stays, so a credit is still not
scanned against built-in markers; private-list terms are still checked everywhere else.
Consequence: a scan without the private list no longer catches the owner's name. That check
now depends on the private list and on the publishing procedure, both kept outside this tree.
Verification: no personal name remains in any tracked file outside the internal release
record; the 11 scanner tests, all 41 Node tests and every shell suite pass; both Claude
manifests pass strict validation.

## 2026-11-13: supervise Windows guard startup outside Node

Problem: the Node-based bootstrap cannot emit a denial when Node itself fails to start.
Options: accept the native host's error behavior, change machine controls, or run a bounded
supervisor independently of Node and explicitly deny when the bridge cannot complete.
Decision: on Windows, register a complete literal PowerShell command that supervises Node.
It reads bounded input, waits at most 18 seconds internally, bounds child output, requires
one positive completion token, and emits a fixed valid denial after any other outcome.
The native timeout is 40 seconds. Keep the existing non-Windows command experimental.
PowerShell policy blocks script files here; the template is used at authoring time only.
The registered command contains the complete reviewed code; no runtime file evaluation,
script policy override, native trust bypass or settings change is used. Package preflight
requires the exact template-generated command. The installed candidate needs native review.
Verification: synthetic inline PowerShell tests cover normal allow/deny, missing runtime,
Node preload crash, empty/extra/nonzero output, excessive input/output and internal timeout.
Outer-shell startup, disabled/untrusted hooks, host-level timeout and detached process
containment remain separate native limits; this fix does not establish unattended support.
Integrated verification: 41 Node tests and all shell suites pass. Older path/recovery fixtures
now provide synthetic fresh quota and matching ownership instead of assuming cached quota
or markers suffice; the odd-path fixture cannot contact the real quota client. The installed
v8's 48 files match its inventory. After the initial rejection for exact-v7-only authority,
the owner explicitly approved the two v8 hooks and their exact hash. Native /hooks trusted only
those two definitions; fresh metadata confirms enabled/trusted with zero errors. Inactive
native use succeeds. The startup crash and missing-lock cases emit explicit denial and no
command item; the crash reports protectedFailureObserved=true and failedHook=false.
Denied-call input is still unverified. The observed Windows startup bug is closed for private
integration while broader native acceptance and public release gates remain open.

## 2026-11-12: retain the native acceptance block after an interpreter crash

Problem: native discovery and trusted explicit denials do not establish behavior when
the hook interpreter fails before the denial bootstrap runs.
Options: infer safety from happy-path denials, add another JavaScript catch, or test the
failure with a harmless native command and retain the independent enforcement gate.
Decision: preserve the installed definitions and native controls; inject a synthetic Node
startup crash only in a disposable read-only client. Keep unattended Codex unavailable
when the host proceeds after hook failure. A wrapper inside the failed interpreter cannot
enforce the missing boundary; native mandatory enforcement or an independent constrained
execution environment must be evaluated before further unattended acceptance.
Verification: both approved hooks are enabled/trusted; native context and inactive behavior
work, and four guard blocks are observed. Denied calls lack command execution metadata,
so exact intercepted-call coverage is unverified. The crash causes failed SessionStart/PreToolUse
events and the harmless command exits 0. The regression is an acceptance failure, not a
passing test. See docs/NATIVE-ACCEPTANCE.md and opt-in tests/native-runtime.mjs. No settings,
threshold, credit operation, public release or unrelated hook change was made.
The package allowlist includes the acceptance document so the installation guide's new
link resolves in future prepared payloads. The currently installed v7 payload stays intact.

## 2026-11-12: give git Windows paths, so items stay inside the burn home

Problem: Git Bash doesn't convert a `/c/Users/...` path containing an apostrophe when it
starts a native program, and git and Node then read it as `C:\c\Users\...` or, for `/tmp`,
`C:\tmp\...`. With the default burn home (`~/.burn-my-usage`) under a profile folder such as
`O'Brien Desktop`, `work-item.sh` created item worktrees under `C:\tmp\...`: outside the burn
home, where the guard's folder rules don't expect them. `repo-check.sh` failed on a root
like `~/code`, and `start.sh` couldn't read its commit. Found by the new CI step that runs
the suite from a folder with a space and an apostrophe, after the F1 change landed.

Options: tell users not to have apostrophes in their profile (they can't easily change it);
convert at each git call; normalise the inputs once.

Decision: `lib.sh` converts the burn home to `C:/...` form once (`cygpath -m`, Windows only),
which covers every script that sources it. `work-item.sh` converts a repository argument in
Git Bash form, `repo-check.sh` each root, and `start.sh` the plugin root it hands to git.
The guard and the status line script are unchanged: they compare paths and write files in
bash, which handles either form.

Verification: tests/odd-path.test.sh gains four checks (repo-check under a root with an
apostrophe; the item worktree created inside a default burn home under such a profile, and
git agreeing where it is; start.sh's commit from such a checkout). All four fail on the
previous code and pass now; the full suite passes from the normal path and from a folder
with a space and an apostrophe.

## 2026-11-12: BURN IT ALL raises one run's stop line, armed only by the user

Problem: users asked to let a run go past `stop_at` to 100% when they choose (new-user review
F11). The stop line is the product's cost control: the guard refuses writes once `usage.sh`
says stop, and `stop_at` is capped below 100 so headroom is the default. A run must never be
able to raise it for itself, and a raise must not become a standing default.

Options: (a) an inbox card that raises the line for the next run; (b) the run asks at the
line and waits; (c) the user types a phrase that a UserPromptSubmit hook sees, arming the
current run.

Decision: (c). (a) is a run late; (b) leaves an unattended run waiting, the stuck state the
question-tool block exists to prevent. A UserPromptSubmit hook only ever sees the user's own
message, so the run can't forge it by claiming consent. The message must be exactly `BURN IT
ALL` (capitals, optional ! or .), so mentioning it doesn't arm it. The hook writes
`<burn home>/burn-it-all/<session>`; `usage.sh` uses 100 (wrap at 99) only while that session
holds the run lock; `stop.sh` deletes it; `start.sh` drops an arm older than an hour, so
one typed between runs applies only to the next run in that session. The guard treats the
folder as a run control (no file-tool or shell writes) and refuses any shell command naming
`burn-it-all`, so the run can't feed the hook a made-up message. `config.md` is untouched.
The hook warns that extra usage must be off: sampled usage can overshoot 100%, and the hook
can't see billing settings.

Limits: like the other run controls, a script the run writes elsewhere and executes could
create the file; the guard is a seatbelt, not a sandbox. A run working on this repository
can't name `tests/burn-it-all.test.sh` in a command (run-all.sh still runs it). Every
message in every session now starts one bash for the hook (about 40 ms on Windows) and
exits after a substring check. Codex runs get their own mechanism, built separately; this
hook arms Claude Code runs only. Setup now opens with an explicit cost check (subscription,
not per-token billing; paid extra usage off or capped) and a no-liability disclaimer the
user must acknowledge, repeated in the README.

Verification: tests/burn-it-all.test.sh, 31 synthetic checks covering the exact phrase,
other sessions, the 100% line and wrap window, guard refusals (file tool, touch, redirect,
piping into the hook), removal at stop, the pending arm and its one-hour expiry, and
malformed input. The hook's JSON output has not yet been checked in a live Claude Code session.

## 2026-11-12: refuse to start a run without a usable roots.txt

Problem: a new-user review (new-user review F6) read `[ -s roots.txt ] || return 0` in the
guard as "allow everywhere when roots.txt is missing". Testing showed the opposite:
`outside_roots` returning 0 means "outside", so the guard refuses every write outside the
burn home and temp. It fails closed. But `start.sh` still started a run in that state, which
could then change nothing in any repository, and the comment above the function implied
the check only applied "when setup wrote roots.txt".

Options: leave it (safe but a wasted run); make the guard treat a missing file as an error
of its own; refuse at start.

Decision: `start.sh` refuses with `NO_ROOTS` and creates nothing (no marker, lock or run
folder) unless roots.txt has at least one absolute path, matching the existing `NO_CONFIG`
refusal. The guard is unchanged; its comment now says it fails closed.

Verification: scripts.test.sh adds six checks that fail on the previous `start.sh` and pass
now; guard-paths.test.sh pins the fail-closed behaviour for a missing and an empty roots.txt
(Write and redirect), against a listed root outside temp as the control.

## 2026-11-12: read quoted paths with spaces and apostrophes as the shell does

Problem: on the first real run, with the burn home under a Windows profile folder whose name
has a space and an apostrophe, the guard refused the run's own cleanup and a redirect into
the burn home (new-user review F15). Reproducing it found three defects, two of which
refused too little:

1. Every path was unquoted twice (`check_delete`, the file-mutator check, `--git-dir=` and
   redirect targets unquoted a word and then passed it to `resolve_dir`, which unquoted
   again). The second pass dropped an apostrophe that the first had correctly kept, so a
   path in the burn home no longer matched it. Over-refusal: `rm -rf` inside the run's own
   `worktrees/`. Under-refusal: `rm "<home>/config.md"` skipped the run-control check.
2. The old unquote dropped every quote character, including one inside the other kind of
   quote (`"O'Brien"`).
3. A redirect target was only its first space-separated word, so
   `> "C:/x/my dir/.github/workflows/ci.yml"` was checked as `C:/x/my`. Over-refusal for a
   good path under a spaced root; under-refusal for CI workflows, agent settings or other
   protected files below any folder with a space.

Options: (a) tell users not to put the burn home or roots under paths with spaces or
apostrophes; (b) fix the parsing.

Decision: (b), since (a) leaves the under-refusals for anyone whose repos sit under such a
path. `unquote` now keeps a quote that sits inside the other kind, with the previous
behaviour unchanged for words holding only one kind of quote and for backslashes.
`resolve_path` resolves an already-unquoted word, and the four callers that had unquoted use
it. The redirect scanner joins a quoted target across the words it spans before checking
it; if the quotes never close, it checks the first word as well, as before, so a malformed
command is judged at least as strictly as it was.

Verification: tests/guard-quoting.test.sh, 13 synthetic cases with a home and a root whose
names have spaces and apostrophes; 9 fail on the previous guard (four of them
under-refusals) and all pass now. The full suite and replayed trace cases pass.

## 2026-11-12: a failed worktree removal must not leave a run unable to stop

Problem: on a first real run with a OneDrive burn home, `git worktree remove` failed with
"Permission denied" after git had already deleted the worktree's admin folder. `work-item.sh
finish` exited under `set -e` before releasing the ownership record, `stop.sh` refused while
any record existed, and the guard (correctly) refused the run's own edits to `owned/`. No
documented command ended the run; its guard stayed on until the user deleted state by hand
(new-user review F18).

Options: (a) force-remove the worktree; (b) have `stop.sh` silently drop any record it can't
match; (c) release ownership as soon as the backup verifies, report a leftover folder, and
give `stop.sh` an explicit, narrow `--release-orphans`.

Decision: (c). Force removal could delete files the user's tools are holding, and silent
dropping would weaken the "save before stop" rule. `finish` now records "State: saved" and
releases the record once the bundle verifies, then tries the removal and prints
`LEFTOVER=<path>` for a user job if it fails. `--release-orphans` releases only records whose
path is no longer the top of a git worktree, checks every record before changing any, and
still refuses while a live owned worktree exists. It deletes no folders. Commits live in the
repository, not the worktree folder, so no saved work can be lost; uncommitted files in a
leftover folder stay on disk.

Verification: tests/recovery.test.sh uses a git shim that reproduces the OneDrive failure.
16 of its 23 checks fail on the previous code and all pass now; the full suite passes.

## 2026-11-11: select the compatibility manifest for native hook discovery

Problem: the installed skill was visible but native metadata omitted both hooks when the
portable manifest selected them through its inline OpenAI extension.
Options: copy hooks into shared user configuration, rely on the default hook filename, or
use the documented compatibility fallback and keep host definitions separate.
Decision: retain source portable identity unchanged, but prepare a compatibility-only Codex
payload selecting hooks/codex.json from .codex-plugin/plugin.json. Preserve the canonical
portable manifest at docs/portable-plugin.json in that payload, where native loading does
not select it. Enforce matching name, version and description during package checks.
Preserve Claude's manifest and hook file.
Verification: model-free native probes first compare six layouts on both clients, then
isolate the schema-bearing portable root selector using additional controlled variants.
It suppresses hooks even with compatibility/default-file declarations. The compatibility-only
payload exposes both hooks as untrusted in the normal profile. Temporary uniquely named
fixture registrations in the normal profile are removed by the probe. No trust bypass,
security-default change or authentication-store access is used. Discovery does not establish
trust, native enforcement or unattended acceptance.

## 2026-11-11: refresh Codex quota and preserve verified recovery ownership

Problem: reusing a saved quota sample can miss exhaustion, failed deletion can leave an
old go sample readable, and a marker alone does not establish ownership of an interrupted
run. Failed lock removal can also lose its owner after guard markers have been removed.

Options: shorten cache age and best-effort deletion, or require a fresh supported quota
response for every authorization check and verify recovery ownership independently.

Decision: call only initialization and the supported quota-read method through a bounded
native client subprocess. Use only its new validated result, require both five-hour and
weekly windows and honor service-reported reached limits. Do not redeem resets or retain
account identities or raw diagnostics. Snapshot inspection never authorizes work. Require
matching lock/provider/session for item operations, go for new work, and preserve owner
and marker backups until stop releases the lock. Existing owners may still save work at
stop or unknown. Keep native sandbox, approval and trust controls unchanged.

Verification: synthetic tests cover transport/protocol/output/timeout/termination failures,
missing windows, reached states, failed storage/invalidation, exhausted/unknown quota and
interrupted lock removal. A native quota read succeeded and returned stop. Installed native
skill discovery succeeded but package hook discovery failed on the tested clients; native
enforcement and unattended acceptance remain blocked. A read-only diagnostic makes that
boundary explicit. The private release record retains exact results and remaining gates.

## 2026-11-11: bind native Codex hooks without changing installed controls

Problem: the offline guard expects a normalized envelope and explicit provider identity,
while native Codex events use their own shell/patch fields and supply session identity.
An installer that silently edits existing controls or copies the development repository
could expose private history or create a false impression of native enforcement.

Options: rely on shell-expanded host variables and the Claude hook definition, or package
a separate native bridge and prepare a review copy with explicit runtime contents.

Decision: the portable manifest selects only the Codex hook definition. Startup returns
validated resource/recovery context without creating a run. The tool bridge validates native
session and ownership state, binds provider identity itself, preserves directory semantics
and refuses unsupported overrides. Invalid partial locks and orphaned matching markers
refuse calls. Child-process failures produce denial feedback, never permission grants.
An environment-reading Node bootstrap resolves package paths without shell interpolation.
Preparation creates a new allowlisted copy, local marketplace catalog and checksum inventory;
it never edits existing client settings, installs a plugin or trusts a hook.

Verification: synthetic native events, startup side effects, exact registered shell commands,
prepared-copy contents and refusal paths are tested locally. Package checksums are not an
authenticity signature. Native discovery/trust, host errors/timeouts and unhooked interactive
or hosted tool paths remain acceptance gates; the bridge cannot assert host fail-closed
behavior. Exact results are retained in the private development release record.

## 2026-11-11: separate the shared workflow from host enforcement

Problem: the task workflow is reusable, but its Claude variables, tool vocabulary, session
markers and usage feed cannot establish safe operation in another agent host. Reusing a
Claude quota sample for Codex or accepting only the first target of a multi-file patch
would silently weaken controls.

Options: copy the skill for each host, rename Claude references without changing runtime
contracts, or share the workflow and policy while translating host inputs explicitly.

Decision: keep one shared workflow and small host adapters. Preserve the Claude integration;
add experimental Codex event translation and explicit quota ingestion without installing a
native hook or collector. Scope identity and quota data to the provider and serialize runs
with one burn-home lock. Refuse malformed or unsupported adapter events, validate every patch
target and retain the existing sandbox and approval controls. Native integration acceptance
is deferred; no unattended Codex support claim follows from this implementation.

Verification: synthetic lifecycle, usage and guard tests exercise the shared contracts;
the exact results and remaining runtime gates are recorded in the development release
record. No native session stores or credentials are test inputs. Native discovery, installed
tasks, live quota refresh, continuation and host hook-failure behavior remain separate gates.

## 2026-11-05: review metadata in public deliverables

Problem: a history-free snapshot preserves file contents, and a snapshot helper
can still inherit dates from its source commit. Text scanners do not inspect
binary metadata or archive headers. Options: rely on source scans, or review
the final distributed files and their container metadata as a separate gate.
Decision: require the separate review, descriptive screenshot names, documented
constant archive dates and public-only source ancestry. Keep internal evidence
and development provenance out of public deliverables. Preserve actual Git
event dates and required source attribution. Internal preparation steps remain
in the private release records.
Verification: source review identified inherited dates in the legacy preparation
helper. Its outputs remain private pending a corrected date policy and review.
No packaging implementation or publication occurred in this documentation task.
