# Recurring checks

Checks worth doing regularly. setup copies this file to the burn home, where you switch
checks on or off and add your own. Each run does every check marked `on` whose **Last run** is
blank or older than its **Cadence** (7 days when it names none), before the main queue, then
updates **Last run** and **Last result**. A check that finds work turns it into queue items
like anything else; findings go in the owning repo's docs or the inbox, not here.

To add a check, copy a section and change it. Keep each one read-only unless it says what it
may change, and say what it must never do.

---

## 1. Known vulnerabilities in dependencies

**Status:** on · **Last run:** · **Last result:**

For each repo, run the audit its ecosystem has, read-only: `npm audit --omit=dev` (and with
dev), an already-installed `pip-audit`, `cargo audit`, `govulncheck ./...`,
`bundle audit`. Skip a tool that isn't installed; don't install global tools. Don't leave
the skip only in the run log: add one job card per missing tool ("install pip-audit so 11
Python repos get audited") unless an open card already asks for it.

A fix within the same major version is Build work: bump it on a branch, run the suites, and
say on the card which advisory it closes. A fix that needs a major version is a question.
Note anything with no fix available on the card for the repo's next branch, or as a job.

## 2. Secrets in tracked files

**Status:** on · **Last run:** · **Last result:**

Search tracked files only (`git ls-files`, then `git grep`) for things that look like live
credentials: private key blocks, `AKIA[0-9A-Z]{16}`, `ghp_`/`github_pat_`, `sk-` keys,
`xox[abp]-` tokens, `-----BEGIN`, passwords in connection strings. Use `gitleaks detect
--no-git` or `trufflehog filesystem` if installed.

**Never print a value**, not even part of it. Report the file and line only. A likely live
secret is a hard stop for that repo and a job card at the top of the inbox: the user rotates
it first, then decides whether history needs cleaning (which a run never does).

## 3. Loose ends

**Status:** on · **Last run:** · **Last result:**

Across every repo: uncommitted work, commits on a default branch that were never pushed,
stashes, stray worktrees, repos left off their default branch, and `burn/` branches older than
three weeks with no answer. Never commit, stash or discard any of it; list it.

Usually the outcome is one job card: "these repos have work that isn't pushed", with the
exact commands, and a nudge on old branches ("merge, bin or defer?").

## 4. CI health on default branches

**Status:** on · **Last run:** · **Last result:**

For repos with a GitHub remote and `gh` signed in: `gh run list --branch <default> --limit 5`.
A red default branch is the first Build item for that repo if the cause is clear from the log
(`gh run view <id> --log-failed`); otherwise a card with the failing step and your best guess.

## 5. Docs: what agents load, what's out of date, what's broken

**Status:** on · **Cadence:** 28 days · **Last run:** · **Last result:**

Every Markdown file in each repo not marked `skip`, with the most care for the instruction
files agents load at the start of every session (CLAUDE.md, AGENTS.md, their imports and
rules), because every line there is paid for in every session and competes with the task.
It replaces the older README-only check. Budgets and their sources: `docs/DOCS-BUDGET.md` in
the plugin.

| What | Warn | Error |
|---|---|---|
| Each file loaded at startup | over 200 lines | |
| Everything loaded at startup, per agent | over 32,768 bytes | Codex's project files over its cap |
| Memory index (when the user names one below) | over 160 lines or 20,000 bytes | over 200 lines or 25,000 bytes |
| Instruction file below the root, or rule with `paths:` | | over 40,000 characters |
| Any other Markdown file | over 100,000 bytes | over 256,000 bytes |

Errors mean an agent loses content: Codex stops loading, Claude drops or truncates, a
whole-file read is refused, or a link or import leads nowhere. Warnings are prompts to review.

1. **Measure.** `bash "<scripts>/docs-budget.sh" <repo>` for each repo, with `--memory` and
   `--cap` when the notes below give them. It's read-only and prints findings and one `load`
   line per agent (bytes, tokens at four bytes each, lines that read as rules, files). Put
   each repo's load figures on **Last result**, so the next run can show the trend.
2. **Fix what is provable**, on one `burn/` branch per repo:
   - a broken link or import: find the target's new path (`git log --follow
     --diff-filter=R --name-status -- <old path>`, or the same file name elsewhere); if there
     is none, unlink the text and say so in the commit;
   - a log that only grows (a decision log, changelog or session log) over the doc budget:
     move whole older entries, unedited, into a dated archive file beside it, and leave a line
     saying where they went. Never move an entry that something else links to by heading
     without updating the link.
3. **Read for what a tool can't prove**, in every file named on a `load` line inside the
   repo, every file over a budget, and each README:
   - rules a linter, formatter or type checker already enforces (confirm the config enforces
     it before saying so);
   - procedures for occasional tasks (releases, migrations, one tool's setup) in a file
     loaded every session, which belong in a doc read when needed;
   - a bare path with no word on what it is for or when to read it;
   - an instruction file with one commit since it was generated, never revised;
   - instructions that conflict, in one file or across the user's and the repo's files;
   - the same rule in more than one loaded file;
   - dated history in an instruction file ("since March, after the outage..."), which belongs
     in a decision log;
   - anything a doc names that no longer exists: files, scripts, commands, flags,
     environment variables, functions, headings. Grep before claiming. Don't run commands
     that install or change anything to find out.
4. **Challenge each finding** from step 3 before it counts, as in check 6: argue that it's
   wrong, using the files themselves. Conflicts most of all: detectors flag them wrongly
   about half the time.
5. **Who decides.** Anything that changes what an instruction tells an agent (deleting,
   moving, rewording or splitting a rule or an instruction file) is a decision card with the
   proposed text, never a fix: agents' behaviour changes with it. So is a doc over budget
   that isn't a log, with the split proposed as an outline. Files outside the roots (the
   user's own instruction files, a memory index) get cards only.

Never delete a doc, rewrite history, or read the agent's session store. Measuring is
read-only; changes go on branches.

**Here:** (memory index path and Codex cap, if any: `--memory <file>`, `--cap <bytes>`)

## 6. Security review of new commits

**Status:** on · **Cadence:** 28 days · **Last run:** · **Last result:**

Check 1 covers published advisories and check 2 leaked credentials, and a run reviews only its
own branches. This reads every commit that reached each repo's default branch since the last
review, whoever wrote it, for flaws the change adds or exposes: injection, missing or broken
authorisation, path traversal, unsafe deserialisation or file handling, secrets logged or sent
out, unsafe defaults.

1. **Range.** For each repo not marked `skip`: from its commit in the table below to the tip of
   its default branch (the remote's, when it has one; `repo-check.sh` has just fetched). With no
   row yet, start at the newest commit older than 30 days (`git rev-list -1 --before="30 days
   ago" <branch>`), or the first commit. No new commits: skip the repo. `git log`, `git show`
   and `git diff` read the range without touching the checkout.
2. **Read where it matters first:** code that takes input from outside, authentication and
   sessions, files and paths, processes and shells, network calls, secrets. Read enough of the
   surrounding code to judge whether a flaw can be reached. In a large range, say on **Last
   result** what was left unread.
3. **Write each candidate down** in the run folder (`security-review.md`): file and line, the
   commit that brought it in, what an attacker controls, how it reaches the flaw, what they get.
4. **Challenge each candidate before it counts.** If delegation is authorised and available,
   give it to a fresh reviewer that didn't find it, with the code but not your reasoning, and
   ask it to show the flaw can't be reached or doesn't matter. Otherwise make that case
   yourself, in writing. Keep only candidates with a concrete path from outside and a real
   consequence, and note why each other one was dropped.
5. **Each survivor is work.** A small, clear fix is a Build item: its own branch, with a test
   that fails before the fix (workflow.md section 4). A fix that changes a security default,
   needs a design choice or touches production is a decision card (section 3). Put the
   severity on the card. Signs the flaw has already been used are a hard stop.
6. **Keep exploit detail out of anything that leaves the machine.** The notes stay in the run
   folder, never in a repo's docs. Where the remote is public, the branch name and commit
   message say what the fix does, not how to exploit the flaw.
7. **Update the table** with the commit each repo was reviewed up to.

Never run the code under review against anything live, install a scanner, or send code to an
outside service.

| Repo | Reviewed up to | Date |
|---|---|---|
