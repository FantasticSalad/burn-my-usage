# Setup

Contents: requirements, burn home, repos, pushes, usage, status line, guard, inbox, optional checks, run.

First-time setup, with the user present. Resolve `<skill>` and `<scripts>` as literal paths using the host binding. Ask the user where it says so, offer
sensible defaults, and keep it to a few minutes. Never edit a settings file without showing
the change and getting a yes. Re-running setup is safe: it keeps existing files and only
fills gaps, unless the user asks to start over. If `config.md` and `roots.txt` already exist
and `start.sh --paths` shows the expected burn home, setup was stopped for a restart: show
the saved answers in a few lines and continue at step 6.

## 1. Check this is the right tool for them

**Costs first, before anything else.** Ask the user to confirm both, plainly:

1. They're on a subscription plan, not per-token billing (an API key, Bedrock, Vertex or
   Foundry). On per-token billing every token a run spends is charged and there is no spare
   usage; continue only if they still want to, with provider-side spending caps.
2. Paid extra usage is off in their account's usage settings, or capped at an amount they're
   happy to pay. With it on, the host keeps going past the weekly limit and bills them.

Then show this, word for word, and continue only once they've acknowledged it:

> Burn My Usage is provided as is, without warranty of any kind (see LICENSE). The stop line
> works from sampled usage and a run can overshoot it; BURN IT ALL takes a run to 100% on
> purpose. Your billing settings are the only reliable money boundary. You are responsible
> for any charges that running it incurs, and the author accepts no liability for them.

Explain in two or three sentences what a run does and what it never does (workflow.md section 0).
Recommend a stop line of 90% or lower; a sampled usage line is not a spending guarantee.

## 2. Burn home

Default `~/.burn-my-usage`. Recommend a local folder. If the user wants to answer the inbox
from their phone and asks about a synced folder (Dropbox, OneDrive, iCloud Drive, Syncthing)
or a private git repo, tell them first what the whole burn home holds, because all of it would
sync:

- every item's live git worktree (`worktrees/`). Sync clients hold files open, and on the
  first real run OneDrive made `git worktree remove` fail, leaving folders to delete by hand.
- a Git bundle of every branch (`backups/`), holding the full history of private repos,
  which would then be uploaded to the sync provider.
- `usage.json`, rewritten on every status line refresh, and the status line script in
  `bin/`, which runs on every refresh. A synced copy from another machine would be run.

A burn home that is itself a git repo would contain nested worktrees and bundles. Let them
choose; a local folder is the recommendation until only the files they edit can be synced.

A different location needs `BURN_MY_USAGE_HOME` available to the host's scripts and
guard. Follow the host binding, and show and obtain approval for any settings change.

Create the folder, then copy in from `<skill>/templates/`: `config.md`,
`INBOX.md`, `wishlist.md`, `jobs.md`, `lessons.md`, and `<skill>/recurring.md`. Don't
overwrite files that exist.

## 3. Repos

Ask where their repos live (offer folders that exist among `~/code`, `~/src`,
`~/dev`, `~/projects`, `~/repos`, `~/git`, `~/github`, `~/Documents/GitHub`, and on Windows
also `C:/src`, `C:/dev`, `C:/repos` and `C:/git`, plus Other). If none of them
exist, say so before asking for a path, so an empty list doesn't look broken.
Several folders are fine. Run `bash "<scripts>/repo-check.sh" --no-fetch --summary
<folders>` and show its table and open-work lines, idle days included. The full scan, with
raw worktree and branch lists, is for runs.

Ask which repos to **skip** entirely (client work under NDA, anything they don't want touched),
and whether any deserve **high** priority. Everything else is tiered by recent activity.

Say plainly that `skip:` is an instruction to the run, not an enforced boundary: the scanner
still fetches and inspects every repository under a root, and the guard doesn't stop the run
reading a skipped repo's files. If a repo must not be read, don't list its parent folder as a
root: list each other repository's own path as a root instead, and leave that one out.

Write the folders to `roots:` in `config.md` and, one absolute path per line, to `roots.txt`
in the burn home. The guard reads `roots.txt` and refuses edits outside those folders, the
burn home and temp directories.

## 4. Pushing branches

Ask:
- **never (recommended):** keep every branch local, with a verified backup bundle.
- **private:** push `burn/` branches only to private GitHub repos, so CI runs
  on them and they're backed up. Public repos keep their branches local, because a pushed
  branch on a public repo is visible to everyone. Needs `gh` signed in to check visibility.
- **all:** push to every repo with a remote.


Write `push_branches:`. Only the origin remote is supported. Private mode rechecks the
origin push destination with gh before every push and refuses unknown visibility.
Existing config is preserved; never silently change an existing push choice.

## 5. Usage line

Ask what share of the weekly limit a run may take, counting what they used themselves
(80, 90 (recommended), 95). Write `stop_at:`.

Then ask whether a plain `/burn-my-usage` should check usage at all. `run` (recommended)
stops at that line. `until-limit` suits someone who mostly starts runs with plenty of usage
left, or from a client whose status line doesn't refresh: no stop line, and Claude Code's
own usage limit ends the run. Only with extra usage off: with it on, the limit never comes
and the work past it is billed. Write `default_mode:`.

Last, ask about Burn's own ideas. A run with nothing left to do writes ideas for them to pick from. It can
also build a few of the small, safe ones without waiting for a yes, each on a branch that says so, for
them to merge or bin. That uses spare usage. Ask how many may wait for them at once, in all their repos
together: 3 (recommended), another number, or 0 to have ideas written down only. Write `build_ideas:`. A
`config.md` from before this has no such line, which counts as 0. If they already have an inbox page, publish
the template again (step 7), so that it can show which branches are such ideas.

## 6. Usage and guard

Follow the selected host binding for usage and guard verification. Show any proposed
settings change and obtain the user's approval before applying it. Missing or stale usage
means an unattended run saves its work and stops. Sampled percentages cannot guarantee
zero paid usage; use provider billing controls for a money boundary.

## 7. The inbox, where they'll see it

Don't rush this step. Say why it matters: a run does what they've answered, and a repo with
`max_open_branches` branches waiting gets no new ones. An inbox nobody opens stops the runs. A
few minutes most days keeps it moving.

### The page (recommended, Claude Code only)

Offer it if this session has the `Artifact` and `ArtifactData` tools, or the
`claude-artifacts` tools (`publish_files`, `db_list`, `db_write`, ...). Some hosts list a tool by
name only until it is loaded, so look for them and load them first. Without them, or if the user
says no, go to "Without the page". If `inbox_page:` is already set, keep that page and go to
item 5. Otherwise recommend the page, explain it plainly, and ask:

- It is a private page on claude.ai where they answer cards with one tap, from a phone too.
  Only they can open it, and its data is readable and writable only by its owner.
- Every card a run writes to `INBOX.md` is also sent there, so card text (repo and branch
  names, what a change does, questions) is stored on claude.ai. Secrets never go on a card.
- A run can add and update cards but can't answer them, and can't publish or share pages.
  Approving a branch there approves the exact commit shown, and the merge stays local unless they
  set a `land_script` (step 8).

If they want it:

1. Publish `<skill>/templates/inbox.html` with icon `inbox` and these capabilities:
   `{"db": {"rules": [{"path": "items", "read": "owner", "write": "owner"}, {"path": "answers", "read": "owner", "write": "owner"}]}, "user": {}}`.
   With the `Artifact` tool, pass them as `capabilities`. With the `claude-artifacts` tools,
   publish with `publish_files`, then call `read_declaration` for the page's version and
   `declare_capabilities` with that `base_version` and the same object as `capabilities`.
   Confirm the result says only they can read it.
2. Check the rules: a list of `items` as the admin level (`ArtifactData` with
   `as_level: "admin"`, or `db_list` with `asLevel: "admin"`) must return nothing.
3. Show the URL and, with their yes, write it to `inbox_page:` in `config.md`. With the
   `claude-artifacts` tools, also write the page's slug (the UUID `publish_files` returned)
   to `inbox_page_id:`; those tools read a page only by its id.
4. Mirror the open cards in `INBOX.md` to the page ([inbox.md](inbox.md), "Publish, with a
   page"). Tell them not to share the page or change its access rules: an answer there
   approves merges on their machine.
5. **Pin it.** With the `claude-artifacts` tools, ask, then call `pin_artifact` with the page's
   slug. If that tool is missing or refuses, they open the page on claude.ai and choose **Pin to
   sidebar** in its three-dot menu. Only they see their pins. It then sits under **Pinned** on
   claude.ai and in the Claude desktop app. The iPhone app is getting pins gradually. On a phone
   that doesn't show them, they can sign in to claude.ai in the phone's browser, open the page's
   link there and add it to the home screen.
6. Ask them to open it from the pin now, and on their phone if they want it there. If they can't
   find it, sort that out before going on.
7. Ask whether the page may open in their browser when cards are waiting, as they start a run and as
   they ask for their inbox (`/burn-my-usage inbox`). They are at the keyboard then, and a run that is
   starting can use what they answer. It happens at most once in six hours, and never when a run ends.
   Recommend yes, and write `open_inbox: yes` or `open_inbox: no`.

To update the page after a plugin update, publish the template again to the same URL,
leaving `capabilities` out so the rules stay as they are. A page set up before the
`claude-artifacts` tools has no `inbox_page_id:` yet: `get_artifact` with the page's URL
gives the id to write there. To stop using it, clear `inbox_page:`; runs go back to
`INBOX.md` alone.

### Without the page

The inbox is `INBOX.md` in the burn home. Give its full path, open it in their editor if you can,
and suggest keeping it as a pinned tab. Say that `/burn-my-usage status` shows what's waiting, and
that running setup again adds the page later.

### A notification when a run ends (optional)

Offer it with or without the page, where the host binding has one: a single notification at the
end of a run, saying how many cards wait, or that none do, with the page's link if there is one.
It never names a repo or quotes a card. Write `notify: yes` or `notify: no`; only their yes makes
it `yes`.

## 8. Optional

- **Issues:** offer `issues: on` with a label (default `burn-ok`). Only issues they or
  `trusted_issue_authors` wrote are used, because anyone can file an issue on a public repo.
- **Extra deny patterns:** `guard-deny.txt` in the burn home, one regular expression per line,
  for their own deploy scripts and the like (`deploy\.sh`, `make (release|ship)`). A shell
  command that matches a line is refused. With `read-ok:` in front (`read-ok: deploy\.sh`), a
  run may still read the file with git: `git show`, `git diff`, `git log` or `git grep` as the
  whole command, with no pipe, redirect or second command. Offer the mark only for files a run
  may see. A line without it refuses reads too, and wins when a command matches both. A
  plugin of version 0.2.16 or older doesn't know the mark, and there a marked line refuses nothing:
  add one only where the installed `guard.sh` has `read-ok` in it.
- **Landing script:** only for someone who already lands branches with a script of their own. Without
  one, approved branches are merged locally, and left as a job while the default branch is checked out
  in the user's own folder. With `land_script: <full path>` in `config.md`, a run lands a branch they
  approved with that script, which **pushes the default branch, whatever `push_branches` says**. Say so,
  and write it only on a clear yes. It has to be a Bash script with a file name nothing else has, since a
  run may start nothing else by that name, written without quotes; `start.sh` starts no run on anything
  else. Read it with them and check that it has:
  - `resume <repo folder name> <branch>`: makes a worktree for a branch that exists, and prints its path;
  - `sync <worktree>`: merges origin's default branch into that branch with a plain `git merge`, and stops
    at a conflict;
  - `finish <worktree> [-m <title>]`: syncs again, then lands the branch on origin's default branch.
    It never forces a push or resolves a conflict, and deploys nothing. If a push to the default branch
    deploys one of their repos by itself, tell them an approval would then deploy it.

  The guard holds a run to those and `status`, and to commits the user approved. Approvals they have
  already given count too, so look at the open cards together first. A line in `guard-deny.txt` that
  matches the script still refuses it. If they have an inbox page, publish the template again (step 7),
  so that it says what an approval now does.
- **Wishlist:** show them `wishlist.md`. Jotting things there during the week is what makes
  the runs useful, and saying "wishlist <repo>: <what>" in any session adds a line for them. Most repo plans are prose rather than `- [ ]` checklists, which a run
  can read but often finds held for the user; the wishlist is the reliable way to queue work.
- **Jobs:** show them `jobs.md`, for work to repeat or big work to hold for the end of the week. Read
  [job-ideas.md](job-ideas.md), pick the two or three that suit the repos in the scan, and offer to
  add them (`jobs.sh add`). Add nothing they didn't choose.
- **Audit tools:** from the scan, note which ecosystems their repos use (package.json,
  pyproject.toml or requirements.txt, Cargo.toml, go.mod, Gemfile) and check which audit
  tools are installed (`npm`, `pip-audit`, `cargo audit`, `govulncheck`, `bundle audit`).
  Tell them which repos the weekly vulnerability check will skip, and what to install if
  they want it. Don't install anything yourself.

## 9. Start

Follow the selected host binding's launch instructions and recommend plan mode first.
Finish with a summary of the burn home, what was written, where the inbox is (its link, or the
file's full path) and the next step.
