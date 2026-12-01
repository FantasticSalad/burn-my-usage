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

## 5. Docs that contradict the code

**Status:** off · **Last run:** · **Last result:**

For the README of each active repo: do the install and run commands still work, do the
documented options, flags and environment variables still exist, do the examples still run?
Fix what is clearly stale on a branch; ask about anything that changes what the project
claims to do.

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
