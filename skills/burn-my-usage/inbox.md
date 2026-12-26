# The inbox

`INBOX.md` in the burn home is where every question, branch and job for the user goes, and
where they answer. It is plain Markdown so it works in any editor, and on a phone if the burn
home sits in a synced folder or a private git repo. They answer by ticking one box and
optionally writing a note; the next run acts on it.

Two rules hold it together:
- **The agent writes cards; only the user ticks boxes.** The guard refuses any edit that leaves an
  answer the user didn't give: a new tick, one on another box or card, or a ticked Merge on another
  commit. Never tick, untick or move a tick, and never rewrite an answer.
- **One card per question or branch,** with a stable id, so an answer always maps to one
  thing.

If `config.md` has an `inbox_page`, the same cards are also on a private claude.ai page where
the user answers with one tap, from a phone or anywhere else. Read "The inbox page" below
before Process or Publish; without that setting, skip it.

Contents: layout, writing a card, process, merge approved, publish, the inbox line, the inbox page.

## Layout

```markdown
# Burn inbox

Last run: 2026-10-10 18:40 · 3 decisions (~4 min) · 2 branches · 1 job

How to answer: tick one box per card and add a note if you like. The next run acts on it.
"Needs changes" needs a note saying what to change.

## Decide

### webapp · Retry failed webhooks, or drop them?
<!-- id: webapp-webhook-retry · kind: decision · found: 2026-10-10 · effort: quick -->
**Question.** When a webhook delivery fails, should we retry it or drop it?
**Why it matters.** Three customers' deliveries failed last week and nobody noticed.
- [ ] **A. Retry three times with backoff (recommended).** Adds a retry table; deliveries
      can be up to 10 minutes late.
- [ ] **B. Drop it and log a warning.** No schema change; failures stay silent to customers.
- [ ] Defer
- [ ] Drop the question
**Blocks:** the webhook item on the wishlist. **If never answered:** nothing is built.
**Note:**

## Review

### webapp · `burn/2026-10-10-csv-escaping`
<!-- id: br-webapp-csv-escaping · kind: branch · base: main · merge-order: 1 of 2 · ci: green · tip: 4f0c2ab -->
**What it does.** Quotes CSV fields that contain commas or newlines on export.
**Verified.** 4 new tests fail on main and pass here; full suite green (212 tests).
**Risk.** Low: export only. **Look at:** `src/export/csv.ts`. **Size:** 3 files, +88 −12.
- [ ] **Merge**
- [ ] Needs changes (say what in the note)
- [ ] Bin
- [ ] Defer
**Note:**

## Jobs

### webapp · Rotate the leaked test API key
<!-- id: job-webapp-rotate-key · kind: job · found: 2026-10-10 · where: provider console -->
**Why.** The key in `tests/fixtures/auth.json` was committed in March and is still live.
**Steps.** 1. Revoke it in the provider console. 2. ...
- [ ] Done
- [ ] Drop
- [ ] Defer
**Note:**

## Done

- 2026-10-10 · br-webapp-date-parsing · Merged locally as `a1b2c3d`; push main when ready.
```

Card rules:
- **Heading:** `### <repo> · <the decision in a few words>` for decisions and jobs, and
  `### <repo> · \`<branch>\`` for branches. The guard finds a branch's Merge tick by the repo
  and branch names in this heading, so keep both exact.
- **`tip`** in a branch card's comment line is the commit the card describes
  (`git rev-parse --short <branch>`). A tick on Merge approves that commit and no other, and a
  card without a `tip` approves nothing. When the branch moves, change the `tip` and reopen the
  card in one edit (Process step 2).
- **The comment line** carries the id and fields: `kind` (`decision`, `branch`, `job`),
  `found`, and as needed `effort` (`quick`, `short`, `think`), `base`, `merge-order`, `ci`
  (`green`, `red`, `none`, `local`), `where`, `reopened` (a date, see below), `stacked-on`, `idea`, `tip`.
- **Ids** use letters, digits and `-`, and never change: decisions `<repo>-<slug>`, branches
  `br-<repo>-<branch minus burn/date->`, jobs `job-<repo>-<slug>`.
- **Options:** viable ones only, each with its consequence, the recommended one first and
  marked "(recommended)". Defer and Drop are always offered.
- **Plain words.** The user may be answering on a phone. Most decisions should be `quick`:
  answerable from the card alone in under a minute.

### Stacked branches

A branch started from another `burn/` branch ([worktrees.md](worktrees.md), "Stacking") holds
that branch's commits too. Both cards say so, in plain words the user can act on:

- **The stacked card:** `base: <base branch>` and `stacked-on: <base card's id>` in the comment
  line, a `merge-order` after the base's, and a line `**Stacked on** \`<base branch>\`: merge
  that one first. Merging this one brings its changes too.` **Size** counts only this branch's
  own changes (`git diff <base>...<branch>`).
- **The base card:** a line `**Stacked under it:** \`<stacked branch>\`. Needs changes or Bin
  here affects that one too.`
- On the inbox page, `base` is the base branch, and those two lines go at the start of each
  item's `risk`.

When the base moves after "Needs changes", refresh both cards and say the stacked branch was
tested on the older base.

### An idea built without a yes

A `burn/<date>-idea-*` branch (workflow.md section 6) gets a Review card like any other, and has to say at a
glance that nobody asked for it:

- Its first line: `**Burn's own idea.** You didn't ask for this one. <the idea's plain line> Bin it and it
  won't come back.` If it had options, then `Built as: <label>. It could also be: <the others>.`
- `idea: <the idea's id>` in the comment line.
- On the inbox page, `ownIdea: true` and `ideaId`, which show it as "Burn's own idea", and the same first
  line at the start of `changed`.
- The idea itself is no longer a question. In `ideas.md`, add `Built <date> on \`<branch>\`, waiting for your
  review.` under it, and on the page close its item with that as the `outcome`.
- **Merge** makes it built and wanted. **Bin** is a no to the idea too: write that under it in `ideas.md`,
  and never raise or build it again.

## Writing a card

- **Ask only what blocks something.** If the honest "if never answered" is "nothing much",
  decide it yourself (workflow.md section 3) or don't raise it. One card that settles several
  questions beats several cards.
- **Title the decision, not the topic:** "Track `uv.lock`, or ignore it?", not "Lock files".
- **Context:** only what the options need.
- **Before adding a card,** search the inbox for one about the same thing and update that
  instead.
- **Never put a secret value on a card,** even a partial one.

## Process

At the start of every run (workflow.md step 1.4), once more when the queue empties (workflow.md
section 6, new answers only), and for `/burn-my-usage inbox`.

1. Read `INBOX.md`. For each open card, its answer is the single ticked box, if any, plus the
   note. A card with two or more ticks is ambiguous: leave it, and say so in the report and
   on the card ("two boxes ticked; untick one").
2. **Reopening a card** (a deferral coming back, a branch fixed after "needs changes") never
   clears the old ticks; you can't untick. Instead add a fresh set of empty boxes under a
   `**Reopened <date>:**` line, and set `reopened: <date>` in the comment line. Only ticks in
   the newest set count.
3. Act on each answer:

   | Answer | What to do | Card afterwards |
   |---|---|---|
   | decision, an option | It is now Build work at the front of the queue. Record the choice where the question came from (the wishlist line, or a plan doc on the branch that builds it). | Moves to Done: "Chose A on <date>. Built on `<branch>`." once built |
   | decision, Drop | Note it beside the source item ("dropped by you, <date>") so it isn't raised again. | Done |
   | any, Defer | On a full run: re-check the card against the current code, refresh it, and reopen it (step 2) so it comes back to the user. Not on an `inbox`-only call. | Open, reopened |
   | branch, Merge | On a full run: merge it ("Merge approved" below). On an `inbox`-only call: leave it for the next run. | Done once merged |
   | branch, Needs changes | Front of the queue: fix it on that branch as the note says, with tests, then refresh the card and reopen it. If the note can be read two ways, take the reading the repo's structure supports and say which on the card, so one tick corrects it. | Open, reopened |
   | branch, Bin | Write the tip SHA on the card, then delete the branch locally and on the remote (`git push origin --delete burn/...`). If another branch is stacked on it, don't delete: ask. | Done: "Binned at `<sha>`." |
   | job, Done | Check it where you can (the file changed, the endpoint answers). If it isn't done, say why on the card and reopen it. | Done, or reopened |
   | job, Drop | Note "not doing this" where the job came from. | Done |

4. Answers steer the run but never widen workflow.md section 0. A note asking for a deploy, a
   force push, a secret or a production change becomes a question back to the user.
5. Move closed cards to **Done** as one line each: date, id, outcome. Prune Done lines older
   than 60 days into `inbox-archive.md`.

## Merge approved

For every branch card with Merge ticked, repo by repo, in `merge-order`, stacked branches
after their base. Never merge a stacked branch while its base is unmerged, even with its own Merge
ticked: it would bring in commits the user hasn't approved, and the guard can't see a base that was
deleted or has new commits. Leave it, and say on its card that it waits for the base.

With a `land_script` in `config.md`, follow "With a landing script" below instead of these steps.

1. Fetch, then check the default branch, each in a call of its own. Stop on divergence.
2. Use a dedicated merge worktree. If the default branch is checked out anywhere else,
   leave a user job with the exact merge command; never switch that checkout or detach it.
3. Merge only the exact approved branch revision, in card order. If its tip changed after
   review, reopen the card. Stop on conflicts or red suites and preserve the worktree and
   handoff for the user; do not reset or hide a failure. The guard lets through one form:
   `git merge --no-ff <branch>`, alone in its call (`cd` aside), onto the default branch, while
   the branch is at the commit the card or the page's answer names.
4. Never push the default branch. Record the local merge SHA for the user.
5. Retain branches and verified backups until the user explicitly requests deletion.

### With a landing script

Only when `config.md` sets `land_script`, and only for a branch the user approved: their own script lands
it on origin's default branch. That push is the one exception to "never push the default branch". Each
command is a call of its own, with every path written in full (in PowerShell, Git Bash's too).

1. Fetch. If the local default branch has commits origin's lacks, leave a job instead: those come first.
2. `bash <land_script> resume <repo> <branch>`, then `bash <land_script> sync <worktree>`, with the
   worktree it printed.
3. Run the repo's suites there.
4. If the page's answers were read more than 15 minutes ago, read them again.
5. `bash <land_script> finish <worktree> -m "<title>"`, in the foreground, with the longest timeout the
   tool takes (600000 ms in Claude Code). The guard lets it through only while what would land is the
   approved commit, with nothing on top but clean merges `sync` made. It asks origin first: if origin's
   branch has moved since you fetched, go back to step 2's `sync` and run the suites again. It also
   refuses where the repository's git settings have changed since the run began, or the repository is a
   clone made since: that is a job for the user.
6. Wait until it ends, and touch nothing in that worktree meanwhile. If it was cut off or moved to the
   background, wait, then fetch and see whether origin's default branch has the commit
   (`git merge-base --is-ancestor <tip> origin/<default>`) before anything else.
7. Close the card with the commit that landed. Never deploy it. The script may remove the branch; keep
   the backup.

Stop on a conflict, a red suite or a refusal, the guard's or the script's. Leave the worktree as it is,
and leave the user a job that says what stopped it. Don't resolve or fix it there: that makes a commit
nobody approved, so its card would have to go back to the user with the new `tip`.

## Publish

At the end of every run (workflow.md section 7):

1. Update the header line: date, and counts of open decisions (with rough minutes), branches
   and jobs.
2. A card for every new question, every new branch, and every job only the user can do (a
   login, a console, a secret to rotate, hardware, a payment). Not work a later run could do.
3. Refresh cards for branches that changed this run, and reopen those changed because of
   "Needs changes".
4. Keep each section ordered: Decide by effort (quick first), Review by repo and merge order.
5. Screenshots for "needs your eye" branches go in `RUN_DIR/` and are linked from the card.

## The inbox line

Wherever a reply tells the user about the inbox (the start of a run, its report, and the `inbox`,
`status` and `plan` modes), use this line, so they never have to look for it:

> **Inbox:** 6 to answer (4 decisions, about 8 minutes; 1 branch; 1 job), and 5 ideas: `<where>`

- `<where>` is the `inbox_page` link. With no page, or if this session couldn't read or update it,
  it is the full path of `INBOX.md`, and the ideas get the path of `ideas.md`. Never
  leave it out.
- Count the open decisions, branches and jobs that have no answer yet. A tick or an answer on the
  page is one, Defer included, even while the card is open for the next run to act on. With a page,
  read its answers before counting; reading is allowed in every mode.
- The minutes are for decisions, as the page counts them: `quick` 1, `short` 5, `think` 15.
- Ideas block nothing, so they have their own number: the ones with no answer yet.
- If repos are at `max_open_branches`, add: "`api` and `web` get no new branches until you answer
  theirs."
- Nothing waiting: "**Inbox:** nothing to answer: `<where>`".

**Open the page for them** at two moments only: the start of a run, and `inbox` mode. They have just
typed something, so they are at the keyboard, and what they answer now this run can still use. If
anything waits for an answer, run `bash "<scripts>/open-inbox.sh"`, once. It opens the page in their
browser if `config.md` says `open_inbox: yes`, and prints what it did. Whatever it prints, carry on:
don't open the page another way. On `BAD_PAGE`, say in the report that `inbox_page` in `config.md` isn't
a plain claude.ai address, since they asked for the page and nothing opens. Never at the end of a run,
when it could land on top of whatever they are doing.

## The inbox page

Claude Code only, and set up by the user in setup.md step 7, which recommends it. When `config.md` has
`inbox_page: <url>`, that URL is a private claude.ai page (published from
[templates/inbox.html](templates/inbox.html)) with tabs for Ideas, Decide, Review and Jobs, and
a More tab for deferred and closed cards. The user answers a card with one tap and the answer is
saved at once.

`INBOX.md` stays the record: write every card there first, exactly as above, then mirror it
to the page. A host or session that can't reach the page (Codex, a session with neither
`ArtifactData` nor the `claude-artifacts` tools, a refused or failed call) carries on with
`INBOX.md` alone and says so in the report. Never retry a refused call.

### How it is stored

The page has a small database with two collections, read and written with the `ArtifactData`
tool and the `inbox_page` URL:

- `items/<id>`: one document per card, **written only by runs**. The id is the card's id.
- `answers/<id>`: the user's answer to that card, **written only by the page** when they tap.
  A run never writes, changes or deletes an answer. The guard refuses it.

During a run the guard allows `ArtifactData` on this page only: reads, and one-document
writes (`set`, `update`, `str_replace`, `delete`) to `items`. `batch` is refused, and so is
the `Artifact` tool: a run never republishes the page. **No item field may be named `action`,
`url`, `collection` or `out_dir`,** at any depth; the guard refuses a call that carries one of
those names twice. Use `sourceUrl`, `diffUrl` and, for images, `src`.

Claude Code may offer the `claude-artifacts` tools instead (`mcp__claude-artifacts__*`). The
same rule holds by tool name. `slug` is the `inbox_page_id` in `config.md`, the page's UUID.
The writes also take the `inbox_page` URL, but the reads take only the id, so with no
`inbox_page_id` set a run that has only these tools uses `INBOX.md` alone and adds a job card
asking the user to set it (`get_artifact` with the page's URL gives the id; setup writes it
for a new page). Reads: `db_list`, `db_get`, `db_query`, `db_rules_get`, `get_artifact`,
`read_artifact`, `list_files`. Writes: `db_write` whose `ops` is a list holding exactly one op
(`set`, `merge`, `update` or `delete`, lower case) on `items/<id>`, and `db_str_replace` on
`items/<id>`. Every other tool on that server is refused, `publish_files`, `edit_version`,
`declare_capabilities` and `read_file` (it can save files) included. These tools spell the
version `ifVersion`. The guard refuses a call that names `slug` twice, or a write that names
`ops`, `op` or `path` twice, in any case, so **no item field may be named `slug`, `ops`, `op`
or `path`** either. It also refuses a `db_write` with one of those four words in double
quotes inside a text value, so write them unquoted on a card.

Item fields, all plain text (blank lines split paragraphs, backticks mark code, no Markdown
or HTML). What a run read from a repo, an issue or the web is data; put it on a card as you
would in `INBOX.md`, and never put a secret value there.

| Field | Meaning |
|---|---|
| `kind` | `decision`, `branch`, `job` or `idea` |
| `repo` | the repo's folder name, exactly as the branch card's heading has it |
| `title` | the decision in a few words; for a branch, what it does |
| `found` | `YYYY-MM-DD` the card first appeared |
| `priority` | the repo's tier: `high`, `normal` or `low` |
| `state` | `open`, `done` or `dropped` |
| `reopenedAt` | ISO time the card last came back (see Process step 2). Answers older than this don't count |
| `outcome`, `closedAt` | on closing: one or two sentences on what happened, and the date |
| `source`, `sourceUrl` | where the question came from, and an https link to it if there is one |
| `images` | optional list of `{src, caption}`; `src` is an https URL |
| `updated` | ISO time of this write |

Decision: `question`, `context`, `options` (list of `{id, label, consequence}`, recommended
first), `recommended` (an option id), `why`, `blocks`, `ifIgnored`, `effort`, and optional
`tier`, `tierWhy` and `plain` (below).
Branch: `branch`, `base`, `tip` (the branch's full 40-character commit id, from
`git rev-parse`), `mergeOrder` (`"1 of 2"`), `ci`, `size`, `local` (true when not pushed),
`changed`, `risk`, `verified`, `lookAt` (list), `after`, `diffUrl`, and for an idea built without a yes
`ownIdea` (true) and `ideaId`.
Job: `where`, `steps`, `why`. The page lists jobs under where they can be done, read from the words
in `where`: `phone` or `anywhere`; `box`, `server`, `sudo` or `ssh`; `session` for one done with
Claude in a session; anything else counts as the desk. Start `where` with the place.
Idea: `plain`, `tier`, `tierWhy`, `idea`, `why`, `needs` (what a yes means), `size`, and
`options`, `recommended` and `pick` where the idea has alternatives. One item per entry in
`ideas.md`, id `idea-<mmdd>-<slug>`.

An answer has `item`, `kind`, `action`, `at` (ISO time) and as needed `option`, `options` and
`note`. Actions: decision `choose`, `defer`, `drop`, `reply`; branch `merge`, `changes` (with
a note), `bin`, `defer`; job `done`, `defer`, `drop`; idea `yes`, `later`, `no`, `reply`. A
`merge` answer also carries the `repo`, `branch` and `tip` that were on the card when the user
tapped. A `yes` to a `pick: "many"` idea carries `options`, the list of option ids ticked,
instead of `option`. A `reply` is the user's own answer, in its `note`.

### Ideas: tier, plain line and options

The user triages ideas a few seconds each, mostly on a phone. The page leads each idea with a
coloured tier flag, the title and the plain line, folds `idea`, `why` and `needs` under
Details, and lets the user filter and sort by tier and say yes to every easy one at once. So
every idea item carries:

- `plain`: one or two sentences in everyday words on what would change for the user. No file
  names, code, tool names or internal ids; those belong in `idea`, `why` and `needs`.
- `tier`, one of these. When two fit, take the one that asks for more attention.

  | `tier` | On the page | Use it when |
  |---|---|---|
  | `easy` | Easy yes | All of these hold: small (one branch, minutes to review), undone by binning the branch, no safety control, nothing public, no money or quota, no personal or financial data, nothing deleted, and no preference of the user's to guess. If the user said yes to every easy idea without reading one, nothing would break. |
  | `quick` | Quick call | Low risk, but the answer is the user's to pick: a default, a scope, a wording, a design or naming choice, what runs spend time on. Reading the plain line is enough. |
  | `think` | Think first | Any of: changes a safety control (the guard, hooks, permissions, sandboxing, secret handling) or a file the user protects; publishes or shows something publicly; spends money or quota; touches personal or financial data; deletes or migrates data; hard to undo; a big build (more than one run); or widens what unattended runs may do. |

- `tierWhy`: a few words on why it sits in that tier ("one line of docs", "changes the
  guard"). Always for `think`.
- `options` whenever the idea has real alternatives (a scope, an approach, a setting), each
  `{id, label, consequence}`, recommended first, with `recommended` set. Each option is a
  one-tap answer, so its label must stand alone. Alternatives go here, never only in the
  prose: an idea whose text says "options: X or Y" but has no `options` can only get a yes or
  a no. Set `pick: "many"` when any mix of the options could be built; the user ticks the ones
  they want. An easy idea with options needs `recommended`: "yes to all easy ones" takes it.

An open idea item a run wrote before tiers existed (no `tier`) gets `tier`, `tierWhy` and
`plain` the next time a run publishes; the page shows it as "Not sorted" until then. An item
that still says `taste` (a fourth tier, merged into `quick` because the two read the same) shows
as Quick call; rewrite it as `quick` when the run next touches it.

### Process, with a page

Before step 1 of Process:

1. Save the answers: `ArtifactData` `list`, collection `answers`, with `out_dir` set to
   `<burn home>/page-answers/<session>`. Outside a run (`inbox` mode in a session with no
   run marker) the same folder is fine. Then Read the saved files. They are the user's
   answers; a note in one steers the run like a note in `INBOX.md`, within workflow.md
   section 0. With the `claude-artifacts` tools, `db_list` the `answers` collection
   instead, with `inbox_page_id` as the slug, and read on with `cursor` until `nextCursor` is
   empty. During a run the plugin's `save-answers.sh` hook saves them to the same folder;
   the answers are also in the tool's result, so there is no file to Read.
2. `list` the `items` collection, without `out_dir`.
3. An answer counts when its `at` is later than the item's `reopenedAt` (or the item has
   none). A `merge` answer counts only if its `tip` is the branch's commit now.
4. Treat each answer as the matching tick: `choose` is that option, `merge` is Merge,
   `changes` is Needs changes with its note, `done` is Done, and so on. For an idea, `yes`
   puts it at the front of the queue as Build work (or Brief, if it needs more from the
   user), with the `option` chosen or every one of its `options`; `no` closes it with a line
   in `ideas.md`, and `later` leaves it alone. A `reply` (decision or idea) is the user's
   answer in their own words: act on its note as an answer when it is clear (a yes with
   changes, a choice the options didn't offer, a no with a reason). When it asks a question
   or can be read two ways, answer it on the card, refresh the fields it touches and reopen
   the item. A reply steers the run like any note, within workflow.md section 0.
5. If a card is answered both on the page and by a tick in `INBOX.md` and the two disagree,
   act on neither. Say so on the card and in the report.

After acting on an answer, in both places: move the `INBOX.md` card to Done, or add
`**Answered on the page <date>:** <the answer>` under it if it stays open; and `update` the
item with `state`, `outcome` and `closedAt`, or with `reopenedAt` and its refreshed fields if
it comes back. Pass the item's `version` as `if_version`. Leave the answer where it is.

### Merging what the page approved

The guard lets a merge through on a ticked Merge in `INBOX.md`, or on a `merge` answer saved
this run to `<burn home>/page-answers/<session>/answers`. Either has to name the same repo, the
same branch and the commit the branch is at now. So:

- Keep `tip` right. Whenever a branch moves, `update` its item with the new `tip` and a new
  `reopenedAt`; the old approval then stops counting everywhere.
- Save the answers again (step 1) just before merging, so an approval the user has since
  withdrawn or changed is not acted on.
  An answer saved more than 15 minutes ago no longer lets a merge through.
- Merge the local branch by its name, in a call of its own (`cd` aside: no `&&`, no pipe). The
  guard refuses anything else, `origin/burn/...` at another commit, and any pull of a `burn/`
  branch.
- With the `claude-artifacts` tools, `db_list` the whole `answers` collection before merging: a
  query for `merge` answers would hide a second card that says something else about the same
  branch (treat that as step 5). A `db_list` or `db_query` replaces everything saved before it,
  and counts only once its last page is read; a `db_get` of `answers/<id>` refreshes that one.
  Make these calls one at a time, never in parallel with each other or the merge.
- Only `ArtifactData` and the `save-answers.sh` hook write that folder. Never start the hook
  yourself, and never name the folder in a shell command, not even to list it: the guard refuses
  both. Open a saved file with Read. If the guard still refuses the merge after a good read, the
  approval is missing or is for an older commit: reopen the card and move on.
- If a read reports `no page answers are saved now`, read the answers again once, from the
  first page, with a smaller `limit` if the result was too long to show. If it says so again,
  page approvals can't merge anything this run (Claude Code before 2.1.274 doesn't say which
  server answered, for one). Leave the branch unmerged, add `**Approved on the page <date>
  for <tip>; tick Merge here to merge it.**` under its card in `INBOX.md`, and put the
  message in the report.

### Publish, with a page

After updating `INBOX.md`: one item per open card, with the same id and the fields above;
for ideas, the tier, plain line and options "Ideas: tier, plain line and options" asks for.
`set` a new item; `update` an existing one with `if_version`. Then check the page and the
file agree: every open card in one is an open item in the other. `delete` items closed more
than 60 days ago, when their Done lines move to `inbox-archive.md`. In `plan` mode, read
both collections without `out_dir` and write nothing.
