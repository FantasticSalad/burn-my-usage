# Burn My Usage

<p align="center">
<a href="#install">
  <picture>
    <source media="(max-width: 600px)" srcset="https://raw.githubusercontent.com/FantasticSalad/burn-my-usage/main/docs/visuals/castle-small.png">
    <img src="https://raw.githubusercontent.com/FantasticSalad/burn-my-usage/main/docs/visuals/castle.png" alt="A knight holds a torch as a distant trebuchet fires at the burning castle. Never end a week with spare usage. Put spare Claude Code usage to work while you’re away. Come back to built branches and new ideas for your next run. Install for Claude Code.">
  </picture>
</a>
</p>

I used to end every week with Claude Code usage left over. Now I make sure I get the most out of it every week.

**Paste this into Claude Code** to install, then [finish setup](#install).

```text
/plugin install burn-my-usage --marketplace FantasticSalad/burn-my-usage
```

[Costs](#costs-are-your-responsibility) · [How it works](#how-it-works) · [Inbox](#your-inbox) · [Commands](#commands)

Run `/burn-my-usage` in Claude Code before you log off. It works through your projects while you’re away.

- It [looks after your code](#no-list-no-problem). It reviews what’s there and fixes what’s broken.
- It [builds its own ideas](#it-builds-its-own-ideas) for you to try, if you switch that on.
- It [builds your wishlist](#wish-for-it-in-one-line). One line from you is enough.
- It [runs the heavy jobs](#too-big-for-a-tuesday) you’d never start in the middle of a week.
- It [keeps going all week](#burn-the-whole-week), if you tell it to.

Each change gets its own branch. Everything lands in [your inbox](#your-inbox), and you decide what stays.

**No busywork.** It’s told not to reformat code or rename things just to look busy. It fixes failing tests, patches dependencies with known security holes, tests code that has none, and corrects docs that no longer match the code. That still takes real computing power, so if there’s nothing you want done, leave it off.

**Before you run it**, [check paid extra usage](#costs-are-your-responsibility). API users pay for every token.

## No list? No problem

<p align="center">
<a href="https://raw.githubusercontent.com/FantasticSalad/burn-my-usage/main/docs/visuals/no-list.png">
  <picture>
    <source media="(max-width: 600px)" srcset="https://raw.githubusercontent.com/FantasticSalad/burn-my-usage/main/docs/visuals/no-list-small.png">
    <img src="https://raw.githubusercontent.com/FantasticSalad/burn-my-usage/main/docs/visuals/no-list.png" alt="Your recipe app lost the flour. A test caught half a cup rounding down to zero. Burn fixes the bug while a knight traps a beetle.">
  </picture>
</a>
</p>

Say you’ve written a recipe app. A test has been failing since Tuesday because half a cup of flour now rounds down to zero. Burn can find that test, fix the bug and leave the change on a branch for you to try.

It also checks for out-of-date docs, known problems in your dependencies and work you left in a TODO file. If a fix needs your call, it asks first.

## It builds its own ideas

<p align="center">
<a href="https://raw.githubusercontent.com/FantasticSalad/burn-my-usage/main/docs/visuals/own-ideas.png">
  <picture>
    <source media="(max-width: 600px)" srcset="https://raw.githubusercontent.com/FantasticSalad/burn-my-usage/main/docs/visuals/own-ideas-small.png">
    <img src="https://raw.githubusercontent.com/FantasticSalad/burn-my-usage/main/docs/visuals/own-ideas.png" alt="Burn’s own idea for your recipe app. Change 4 servings to 12 and the app triples every ingredient. A knight stirs an enormous pot of stew.">
  </picture>
</a>
</p>

When there’s nothing left on your list, Burn looks at what your app already does and suggests what could come next. If you let it build small ideas, you can try the new serving sizes before you decide. Each idea sits on its own branch, and one you bin won’t come back.

Setup asks how many may wait for you across all your projects and suggests three. Choose zero and it only writes its ideas down. Big ideas still need your yes first, as does anything to do with money, logins, security or how your app looks and reads to the public.

## Wish for it in one line

<p align="center">
<a href="https://raw.githubusercontent.com/FantasticSalad/burn-my-usage/main/docs/visuals/wishlist.png">
  <picture>
    <source media="(max-width: 600px)" srcset="https://raw.githubusercontent.com/FantasticSalad/burn-my-usage/main/docs/visuals/wishlist-small.png">
    <img src="https://raw.githubusercontent.com/FantasticSalad/burn-my-usage/main/docs/visuals/wishlist.png" alt="A raven delivers your wish. Search should forgive typos. Now a search for “spagetti” finds spaghetti.">
  </picture>
</a>
</p>

Tell Claude Code `wishlist recipe app: search should forgive typos` whenever you think of it. It writes the line down and starts nothing. The next run picks it up. You can try typing “spagetti” on the branch before you merge it.

## Too big for a Tuesday

<p align="center">
<a href="https://raw.githubusercontent.com/FantasticSalad/burn-my-usage/main/docs/visuals/heavy-jobs.png">
  <picture>
    <source media="(max-width: 600px)" srcset="https://raw.githubusercontent.com/FantasticSalad/burn-my-usage/main/docs/visuals/heavy-jobs-small.png">
    <img src="https://raw.githubusercontent.com/FantasticSalad/burn-my-usage/main/docs/visuals/heavy-jobs.png" alt="Two knights ready a trebuchet with a stone in its sling. End-of-week job. Model 10 props in Blender. Each week, pick up where you left off.">
  </picture>
</a>
</p>

Hand over the heavy ones when you think of them. A job can repeat or run once. Give it a migration, ask for tests on the code that has none or hand it the file nobody dares to open.

### Your own jobs

> add a burn job: model the next ten props in Blender at the end of each week

Start a run near your weekly reset and it picks up the job if there’s room. There are [twenty-odd jobs to copy](skills/burn-my-usage/job-ideas.md).

<details>
<summary>When a job runs and how Burn decides whether it fits</summary>

Each job has a repo, a priority, how often it runs and a “Done when”. Only jobs marked **end of week** wait for the last part of your week. By default that’s the 48 hours before your usage resets. If Burn can’t tell when the reset is, it puts the job last.

The first run records what share of your week the job took. Later runs skip it when there isn’t room before your stop line. That estimate needs fresh figures from your status line. An `until-limit` run goes without the estimate.

You set the order. A run can record progress but can’t add a job or change your instructions. Any program a job needs, like Blender, has to be installed already and work from the command line. A job with `repo: none` leaves a report on your machine.

</details>

## Burn the whole week

<p align="center">
<a href="https://raw.githubusercontent.com/FantasticSalad/burn-my-usage/main/docs/visuals/burn-week.png">
  <picture>
    <source media="(max-width: 600px)" srcset="https://raw.githubusercontent.com/FantasticSalad/burn-my-usage/main/docs/visuals/burn-week-small.png">
    <img src="https://raw.githubusercontent.com/FantasticSalad/burn-my-usage/main/docs/visuals/burn-week.png" alt="Hit the 5-hour limit? Burn waits for the reset, then carries on. A knight sits by a campfire at night next to a large hourglass, with the castle still burning across the lake.">
  </picture>
</a>
</p>

Type `BURN THE WEEK` and read the warning. Confirm within ten minutes and Burn starts a watcher on your
computer. It does one run after another, waits out each 5-hour limit and carries on while there’s work left.
You can close the original session. Leave the computer on and awake.

This can use the rest of your week, including what you’d have had in the Claude apps. **Turn paid extra usage
off first.** If the weekly limit interrupts a job, finishing it can use some of the new week’s allowance.

<details>
<summary>What the watcher checks and when it stops</summary>

- **Nothing starts on the first phrase.** It goes ahead only when you type `YES BURN THE WEEK` in the same session.
- **It checks for paid usage.** Claude Code tells the watcher whether paid extra usage is on, how much of each
  limit is gone and when it resets. If paid usage is on, a session would pay by API key or those figures don’t
  come, it ends the session and says why. The first reply comes before that check.
- **It stops** when the weekly limit is used up or resets, when there’s nothing left to do, or after three
  sessions in a row that end within ten minutes. `/burn-my-usage stop` gives the run an hour to finish the item in
  hand. `/burn-my-usage status` says how it’s going or how it ended.
- **It picks up where it left off.** If a session crashes or drops, the watcher carries the same one on. It
  doesn’t survive a restart. Type the phrase again and it goes back to the run it was on.
- **The usual rules apply.** Each change still waits on its own branch for you, and your limit on open branches holds.

This is new. It has been tested against simulated limits, so look in on your first one.

</details>

## How it works

[![Friday evening, you start a run. Overnight, Burn builds and tests the changes. On Saturday morning, you choose what to keep.](https://raw.githubusercontent.com/FantasticSalad/burn-my-usage/main/docs/visuals/how-it-works.png)](https://raw.githubusercontent.com/FantasticSalad/burn-my-usage/main/docs/visuals/how-it-works.png)

Start a run before dinner and leave the machine awake. Burn works on a separate branch for each change and runs the tests. By default it aims to stop at 90% of your weekly limit. When you’re back, try each change and keep it, send it back or bin it.

<details>
<summary>How Burn chooses work, checks changes and paces usage</summary>

- **Choosing work.** Burn starts with your inbox answers. It checks your wishlist, [your own jobs](#your-own-jobs), each repo’s plans, issues you’ve labelled if enabled, and the health of your code. Your priorities affect the order. Once a month it also reviews the commits that reached each repo’s default branch for security flaws.
- **Checking changes.** Each branch has a name like `burn/<date>-<item>`. Burn checks that new regression tests fail on the old code and pass on the new. It reviews each change before committing.
- **Asking first.** Security trade-offs, logins, money, public copy, APIs other code depends on and production changes go in your inbox with a recommendation and what happens if you never answer.
- **Leaving headroom.** Choose a stop line in setup. Usage is sampled, so a run can go past it.
- **Learning.** Each run writes down what went wrong in its own process, and the next run reads it.

</details>

## Your inbox

Every run ends here. **Ideas** has a suggestion for when your hands are covered in dough. **Review** has the new serving sizes ready to try. You might have a question about half an egg.

<p align="center">
  <a href="https://raw.githubusercontent.com/FantasticSalad/burn-my-usage/main/docs/visuals/inbox-ideas.png"><img src="https://raw.githubusercontent.com/FantasticSalad/burn-my-usage/main/docs/visuals/inbox-ideas.png" width="414" alt="Ideas on a phone. Read the steps out loud needs permission to use the microphone. Choose Yes, Later, No or Write an answer."></a><a href="https://raw.githubusercontent.com/FantasticSalad/burn-my-usage/main/docs/visuals/inbox.png"><img src="https://raw.githubusercontent.com/FantasticSalad/burn-my-usage/main/docs/visuals/inbox.png" width="414" alt="Review on a phone. Cook for 12 instead of 4 has been tested locally. Approve the displayed commit, request changes, defer or bin it."></a>
</p>

*The screenshots use the real inbox layout. The recipe app, its cards and its numbers are made up.*

**Approve merge** applies to the exact commit you reviewed. The next full run checks it again and merges it locally. You do the push unless you’ve configured [a landing script of your own](skills/burn-my-usage/setup.md#8-optional). Tap **Needs changes** to say what to fix.

A few minutes here most days keeps it busy. By default, three ordinary branches waiting for review put new work in that repo on hold. Burn’s own ideas have a separate limit.

<details>
<summary>Set up the inbox page or keep everything local</summary>

Setup offers to make a private page on claude.ai and pin it there and in the Claude desktop app. Open it from the pin before your first run. You can also let Burn open it in your browser when you start a run with cards waiting.

Card text is stored on claude.ai if you use the page. If you’d rather keep the cards on your computer, you can make the same decisions in `INBOX.md`.

Already have a page? Updating the plugin leaves it as it was. Ask Claude Code to [update the existing page at the same URL](skills/burn-my-usage/setup.md) to get the new phone layout.

</details>

## What it never does

- Commit straight to your default branch or merge a change you haven’t approved.
- Deploy, publish a package, open or comment on PRs and issues, or send messages on your behalf.
- Read or write secrets, change CI workflows, Git hooks or agent settings, or touch your uncommitted work.
- Delete folders recursively, except its own `runs/` and `worktrees/` folders.
- Ask you anything mid-run. Nobody’s there to answer, so questions go in the inbox.

The skill sets these rules. A hook also refuses many of these actions before they run. It acts in the session that started a run. [SECURITY.md](SECURITY.md) explains what it catches and where its limits are.

## Costs are your responsibility

Check two things before you set it up:

- **You're on a subscription plan** (Pro, Max, Team or Enterprise), not paying per token
  through an API key or a cloud provider (Bedrock, Vertex, Foundry). On per-token billing
  there is no spare usage: every token a run spends is charged.
- **Paid extra usage is off** in claude.ai Settings > Usage, or capped at an amount you're
  happy to pay. With it on, Claude Code keeps going past your weekly limit and bills you.

The stop line works from sampled usage figures, so a run can overshoot it. BURN IT ALL and
BURN THE WEEK go to 100% of your limit on purpose. Your billing settings are the only reliable
money boundary.

Burn My Usage is provided as is, without warranty of any kind (see [LICENSE](LICENSE)). You
are responsible for any charges that running it incurs, and the author accepts no liability
for them.

## Requirements

These instructions cover Claude Code. [Codex support is experimental](#codex-package-experimental).

- Claude Code 2.1.295 or later, signed in with a Pro, Max, Team or Enterprise plan. On an API
  key or a cloud provider every token is billed, so there is no spare usage to burn; setup
  says so and lets you decide.
- git, and bash (on Windows, the Git Bash that Claude Code already uses). No other
  dependencies: no jq, Python or Node.
- `gh` signed in, if you want branches pushed to private GitHub repos or issues used.
- A terminal `claude` session to run it in. Runs learn your usage from Claude Code's status
  line, which refreshes in the terminal; in testing, the VS Code panel didn't refresh it.
- Optional: your ecosystems' audit tools (`pip-audit`, `cargo audit`, `govulncheck`,
  `bundle audit`; `npm audit` comes with npm). The weekly vulnerability check skips repos
  whose tool isn't installed, and setup tells you which.

## Install

**1. Install the plugin.** If you used the command at the top, skip to step 2.

New to Claude Code? [Start here](https://code.claude.com/docs/en/quickstart) and check the [requirements](#requirements).

Open a terminal, type `claude` and press Enter. Use the copy button to get
the whole line below. Paste it at the Claude Code prompt and press Enter.

```text
/plugin install burn-my-usage --marketplace FantasticSalad/burn-my-usage
```

This [adds the marketplace and installs the plugin](https://code.claude.com/docs/en/plugins/install#add-a-marketplace-and-install-in-one-command).
If asked, choose **Install for you** (user scope) to use it across your projects.

**2. Set it up.** [Check paid extra usage](#costs-are-your-responsibility) first. API users pay for every token.
Then paste this into the same Claude Code session and press Enter.

```text
/burn-my-usage setup
```

If Claude Code doesn’t recognise the command, run `/reload-plugins` and try again.

Setup takes a few minutes. It asks where your repos are, which to skip, whether to push
branches, and where your usage line is. It also makes [your inbox](#your-inbox), if you want the
page. It may change two things in `~/.claude/settings.json`,
each shown to you first and only with your yes:

- a `statusLine` command, so runs can see your weekly usage (your own status line keeps
  working);
- `BURN_MY_USAGE_HOME` under `env`, only if you keep the burn home somewhere other than
  `~/.burn-my-usage`. That needs a restart of Claude Code before setup can finish, so setup
  stops there and resumes when you run it again.

"Skip" is an instruction to the run, not a fence: a run can still read a skipped repo under
one of your roots. To keep a repo out of reach, list your other repos individually as roots
rather than their shared parent folder.

## Running it

Start with a dry run. It shows the queue and saves a plan without changing your repos or inbox.

```text
/burn-my-usage plan
```

For a real run, open a terminal in your code folder. Start Claude Code in auto mode and
give it access to your burn home.

```bash
cd ~/code
claude --permission-mode auto --add-dir ~/.burn-my-usage
```

```text
/goal Run /burn-my-usage to the end. Done when its final report is written and stop.sh has printed STOPPED.
```

- **Auto mode** lets it work without permission prompts, with Claude Code's classifier
  checking each action. In manual mode it stops at the first prompt and waits all weekend.
- **`/goal`** keeps it working turn after turn until the run reports it's finished.
- **Leave the session open and the machine awake.** When the 5-hour limit hits, Claude Code
  waits and continues by itself after the reset, but only in an open session.
- **Start it from a terminal `claude` session.** A run knows your usage from the status line,
  and treats data older than an hour as unknown, which stops it. The terminal refreshes the
  status line as the run works; the VS Code panel was seen not to, which left a run about an
  hour. To run from the VS Code panel anyway, use the until-limit mode below.
- **Use a dedicated session.** Until the run stops, that session can only change files in
  your roots, the burn home and temp folders, and only commit on `burn/` branches. Do your own
  work in another session.
- **Stop it** with Esc, then `/burn-my-usage stop`.
- **BURN IT ALL.** Type exactly that, in capitals, in the run's session, and this run goes to
  100% of your weekly limit instead of your stop line. It lasts for this run only (or the next
  one you start in that session within the hour) and never changes your config. A run that
  stops at its line with work left tells you it can. **Turn extra usage off first** (claude.ai
  Settings > Usage): usage is sampled, so a run can overshoot 100%, and with extra usage on,
  anything past your limit is billed.

### Until the limit (VS Code, or any client without the status line)

```text
/goal Run /burn-my-usage until-limit to the end. Done when its final report is written and stop.sh has printed STOPPED.
```

This run has no stop line and never reads your usage. It works until Claude Code's usage
limit stops it: the 5-hour limit or the weekly one, whichever comes first. A hook records
when. The next turn in that conversation finishes the run: it saves the item in hand as WIP,
updates the inbox and writes the report. That turn is either your next message or Claude
Code carrying on by itself after the limit resets, whichever comes first.

- **Extra usage must be off.** With it on, the limit never stops the run, and everything past
  it is billed. Your stop line doesn't apply either: the run can use all that's left of your
  week.
- **Keep the conversation open.** Only the run's own session can finish it. If you close it,
  reopen the same conversation from the history and send any message.
- In the VS Code panel, pick auto mode in the mode menu before you start.
- **Make it the default** with `default_mode: until-limit` in config.md, if you mostly start
  runs with plenty of usage left. Then `/burn-my-usage` alone runs until the limit, and
  `/burn-my-usage run` gives you the stop line for the odd week you want it.

## Your week with it

1. **During the week**, jot a line in `~/.burn-my-usage/wishlist.md` or tell Claude Code “wishlist recipe app: search should forgive typos”.
2. **Before you log off**, start a run and leave the machine awake. The report opens with **Next for you** so you can see which decisions are holding things up.
3. **When you’re back**, open [your inbox](#your-inbox). Try the finished work, then keep it, send it back or bin it. Say yes to any ideas you want built.
4. **The next full run** merges what you approved locally, or lands it with your landing script, fixes what you sent back and builds what your decisions unblocked. `/burn-my-usage inbox` processes answers without starting a run.

Keep the burn home in a local folder. It holds each item's live git worktree, a Git bundle of
every branch (the full history of private repos) and a usage file rewritten on every status
line refresh, so a synced folder uploads all of that and can hold files open: on a OneDrive
burn home, worktree cleanup failed and left folders to delete by hand.

**The inbox page.** Setup recommends it and asks first, because card text is then stored on
claude.ai; `INBOX.md` stays the record either way. A run adds and updates cards there but can't
answer them. Ideas wear a tier flag (easy yes, quick call, think first) so you can sort them in
seconds, and say yes to all the easy ones at once. To pin it by hand, open it on claude.ai and pick
**Pin to sidebar** in its three-dot menu. You can answer from a phone too: if the app there doesn't
show your pins, open the page in the phone's browser and add it to the home screen. The wishlist is
still a local file.

`open_inbox: yes` in config.md opens the page when you start a run, or type `/burn-my-usage inbox`, and
cards are waiting. That's at most once in six hours, and never when a run ends. `notify: yes` sends one notification when a run ends,
saying how many cards wait. Both are off until you say yes. If you set Burn up before these existed,
run `/burn-my-usage setup` again.

## Commands

| Command | What it does |
|---|---|
| `/burn-my-usage` | A full run, in the mode `default_mode` names (`run` unless you change it) |
| `/burn-my-usage run` | A full run that stops at your stop line, whatever `default_mode` says |
| `/burn-my-usage until-limit` | A full run with no stop line, until Claude Code's usage limit; then it wraps up |
| `/burn-my-usage setup` | First-time setup, or fill in what's missing |
| `/burn-my-usage plan` | Build and show the queue; change nothing |
| `/burn-my-usage inbox` | Process your answers only |
| `/burn-my-usage wish <text>` | Add one line to your wishlist, as "wishlist <text>" does; starts nothing |
| `/burn-my-usage job <text>` | Add one of [your own jobs](#your-own-jobs); with no text, list them; starts nothing |
| `/burn-my-usage status` | Usage left, open branches, inbox counts, and how [the whole week](#burn-the-whole-week) is going |
| `/burn-my-usage stop` | End the run in this session, or BURN THE WEEK if it's on |
| `BURN THE WEEK` | Asks you to confirm, then [keeps running](#burn-the-whole-week) until your weekly limit is used up or there’s nothing left to do |

## Files

Everything lives in `~/.burn-my-usage` (or `$BURN_MY_USAGE_HOME`):

| File | Who writes it | What it is |
|---|---|---|
| `config.md` | you | roots, usage line, push policy, repo tiers, notes |
| `wishlist.md` | you (by hand or "wishlist X") | things to do when there's usage to spare |
| `jobs.md` | you (by hand or "add a burn job") | work to repeat, or big work for the end of the week; runs fill in the dates |
| `INBOX.md` | both | cards from the run; your ticks and notes |
| `recurring.md` | both | recurring checks you switch on or off; runs update their dates |
| `lessons.md` | runs | what your runs learned |
| `ideas.md` | runs | ideas for later; `build_ideas` in config.md says how many small ones may be built and waiting for you at once |
| `runs/<date>/` | runs | each run's queue and log |
| `guard-deny.txt` | you | extra command patterns to refuse, such as your deploy script; `read-ok:` in front of one still allows plain git reads |
| `usage.json` | status line | your plan's usage, for pacing |

## Questions

**Will it cost me money?** [Check your billing settings](#costs-are-your-responsibility) before your first run.
API use is billed per token. On a subscription, turn off paid extra usage if you want to stay within your allowance.

**Will it push to main?** Only if you set `land_script` to a script of your own that pushes
approved changes. Otherwise merges stay local and you handle the push.

**What about public repos?** New installations keep branches local. Private mode pushes only to
verified private origins. Choosing `all` also allows pushes to public repos, where anyone can see the branch.

**What if I'm using the machine when it runs?** Don't start a run in repos you're actively
editing. It won't touch uncommitted work, but two people on one branch is still a bad idea.

**Why Markdown for the inbox?** You can open it in any editor and see what changed.
Burn writes the file first, even when you’ve set up the page for one-tap answers.

## Development

The workflow is shared; host adapters supply session identity, tools, guard events and usage
samples. The published runtime remains Claude Code. This development tree includes an
experimental Codex package with startup context and native guard wiring; installed hook
enforcement and unattended continuation are still acceptance gates. See
[host architecture](docs/HOST-ARCHITECTURE.md) for the boundary.

### Codex package (experimental)

The source includes a portable Codex manifest and a separate hook definition. Prepare a
review copy in a new absolute folder, then check its inventory and local dependencies:

```text
node scripts/codex-package.mjs prepare ABSOLUTE_NEW_FOLDER
node scripts/codex-package.mjs check ABSOLUTE_NEW_FOLDER
```

Preparation copies an explicit runtime file list and SHA-256 inventory. It does not install
the package or edit Codex settings. Manual desktop installation and hook trust are described
in [Codex installation](docs/CODEX-INSTALL.md). Node 18+ is required; on Windows, configure
`codex_bash` in the burn home's config or `BMU_BASH` with the installed Git Bash path.
The native hook bridge derives identity from Codex events. Startup only supplies context;
it does not start a run. Live quota checks now use the supported local app server; each
authorization check refreshes instead of reusing a cached allowance. Native unattended
acceptance remains blocked. A compatibility manifest fixes the hook-discovery mismatch
found in tested Windows clients; native trust and enforcement still need acceptance. The
installation guide includes a read-only discovery/trust diagnostic.

### Tests

<details>
<summary>Local tests, manifest checks and the optional live run</summary>

```bash
bash tests/run-all.sh
```

Core tests use bash, git, sed and awk. Optional release and Codex tests need Node 18+; CI runs
both on Linux, Windows (Git Bash) and macOS with the system bash 3.2.

After changing the guard or its tests, show the tests can fail:

```bash
bash tests/mutate.sh edits.txt
```

`edits.txt` lists breaks to make, each a `file:`, the exact text to replace (`from:`) and what
to put there (`to:`). Each break gets its own copy of the tree next to an unbroken one, every
suite that tests the guard runs in both, and the output says how many new failures each break caused. It exits
1 if a break caused none, and 2, running nothing, if a `from:` isn't in its file exactly once.
The top of `tests/mutate.sh` has the format and options. Each copy takes as long as those
suites do (minutes on Windows), so keep the list short or name one suite.

`claude plugin validate . --strict` checks the manifests. `evals/` holds `claude plugin
eval` cases for whether the skill triggers when it should.

`bash tests/e2e/run.sh` does a real headless run on two throwaway repos and checks what it
left: a `burn/` branch whose tests fail on the old code, an untouched default branch and
untouched uncommitted work, an inbox card with no boxes ticked, and the guard switched off at
the end. It uses about 40 turns of your plan, so it's run by hand, not in CI.

Replay accepts only explicitly supplied synthetic or sanitised exported fixtures.
It makes no model calls, needs Node 18+, and never searches a native history store by default.
[docs/guard-replay.md](docs/guard-replay.md) explains its limitations.

[SECURITY.md](SECURITY.md) has the threat model and the decision log. [docs/DESIGN.md](docs/DESIGN.md)
explains how the pieces fit and why.

</details>

MIT licence: see [LICENSE](LICENSE).

## Isolation, recovery and commit checks

Every item uses a linked worktree, including clean repositories. The original checkout
stays on its existing branch. A staged text scanner blocks commits on possible credentials
or scanner errors, and reports only location/category. A commit is also refused when its
staged changes include agent, CI or git configuration, however the file was changed, because
a pushed branch runs its CI workflow with the repository's secrets. Finished items have
verified local Git bundles in the burn home's backups/ and task notes in handoffs/. Unmerged
branches, worktrees and stashes from all sessions are reported; other sessions' work is left
alone.

## Configuration defaults

Setup writes the folders you approve to `roots.txt` and keeps your existing settings in
`~/.burn-my-usage/config.md`. Set `BURN_MY_USAGE_HOME` to use a different local folder.

| Setting | Default | What it controls |
|---|---|---|
| `default_mode` | `run` | A normal run uses your stop line. [Until the limit](#until-the-limit-vs-code-or-any-client-without-the-status-line) works without one. |
| `stop_at` | `90` | Percentage of the weekly limit, above 0 and below 100 |
| `end_of_week` | `48` | Hours before reset when end-of-week jobs can start |
| `ideas` | `yes` | Suggest ideas when the queue is empty |
| `build_ideas` | `0` | Small ideas that can be built and waiting across all repos. Setup suggests three. |
| `max_open_branches` | `3` | Other branches awaiting review per repo |
| `open_inbox` | `no` | Open the page with cards waiting when you start a run or ask for your inbox |
| `notify` | `no` | Send one notification when a run ends |
| `push_branches` | `never` | Keep branches local, push to verified private repos (`private`) or allow public repos too (`all`) |
| `land_script` | Empty | Your own script to land and push approved changes |
| `require_guard` | `yes` | Limit an unguarded run to writing briefs |
| `issues` | `off` | Include labelled issues by you or a trusted author |
| `burn_label` | `burn-ok` | Label for issues Burn can pick up |
| `trusted_issue_authors` | Empty | Other GitHub users whose issues Burn can pick up |

<details>
<summary>Repo lists, recurring checks and optional guard settings</summary>

The high, low and skip lists and run notes start empty. Pushes use `origin` only. Private mode
checks the effective push URL with `gh` and refuses public or unknown visibility. Burn refuses
multiple push destinations. The guard checks canonical paths for file writes and literal
redirects and refuses paths with parent traversal.

**Recurring checks.** `recurring.md` holds the checks, how often they run and when they last ran.
Dependencies, secrets, loose ends and CI run weekly. A security review of new commits and a docs
check run every 28 days. The docs check uses `scripts/docs-budget.sh` to compare startup files and
Markdown files with the limits in `docs/DOCS-BUDGET.md`.

A seventh check is off by default. It uses a mail connector you already have to find replies you
owe or are waiting on and compares them with files for matters you track. It changes nothing in
your mail or online. Read [the decision record](SECURITY_DECISIONS.md) before switching it on.

Setup copies `recurring.md` once. If your copy predates 0.2.15, update sections 2 and 7 and the
changed line of section 6. Keep your **Status**, dates, **Here** and the table in section 6.

**Optional guard settings.** A run can’t edit these files.

- `guard-deny.txt` adds a command pattern per line. A pattern like `read-ok: deploy\.sh` still
  allows plain `git show`, `git diff`, `git log` and `git grep` reads.
- `guard-allow-mcp.txt` names connector (MCP) tools you’ve reviewed, one per line, such as
  `mcp__playwright__browser_navigate`. A run uses only tools whose names say they read (`get`,
  `list`, `search`) and the ones you name here. Use `tool field=value` to limit a required field to
  one value, such as a document ID. Repeat the line for another value.
- `guard-allow-ssh.txt` lists hosts a run can reach with session-only options, one per line as
  typed after `ssh`. This grants a remote shell. List only hosts where you accept unreviewed changes.

`statusline-next` preserves the previous status line command, and a run can’t change it. In
`recurring.md` a run updates only its records: dates, results, reviewed commits and places you’ve
cleared. Burn keeps runtime state in
`usage.json`, `usage/`, `active/`, `run.lock/`, `owned/`, `runs/`, `week/` and `guard.log`.
The plugin never asks for credential values.

</details>

## Runtime and cost limits

The published release supports Claude Code only. The shared workflow and experimental Codex
adapter in this development tree do not establish native Codex runtime support; the remaining
checks are listed in [host architecture](docs/HOST-ARCHITECTURE.md). claude.ai is unsupported.
Fresh usage is required for unattended changes. With missing or stale data a run with a stop line
won't start: open a terminal `claude` session, send one message to refresh it, and start again.
If the data goes stale mid-run, the run saves a handoff and stops, including in headless
sessions. An until-limit run needs no usage data. Disable paid extra usage or use provider-side
caps: a percentage sample cannot guarantee no overage. Pushing can consume CI minutes.
The Claude hook uses onFailure: block; a missing or crashing script can block normal sessions,
until the user repairs or disables the plugin. Setup shows any setting change first.

## Network and data

Repository source, plans and issue context enter the selected host's model service as
part of normal agent work. Optional GitHub features use api.github.com and the configured
origin at github.com; pushes send branch contents and can run CI. Other configured git
hosts are used only in explicitly enabled all mode. Dependency installs/audits can contact
the package registries named by each project's lockfiles, and documentation lookups contact
the requested sites. Review project scripts before running them: children are outside
string-level enforcement. There is no plugin telemetry or model API client. Authentication
stays inside approved git/gh/agent clients. Offline adapter tests use synthetic inputs and
make no model calls. The plugin never discovers usage by reading authentication files or
native session stores.

The [guard review](docs/GUARD-REVIEW.md) records the gaps it reproduced, their fixes and what
still isn't covered. [Eval accounting](docs/EVAL-ACCOUNTING.md) explains how eval results are
checked. The plugin has not yet had an independent security review.
