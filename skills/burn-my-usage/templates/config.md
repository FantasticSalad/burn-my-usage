# burn-my-usage config

Every run reads this. Edit it freely; a run never changes it (the guard refuses).

## Settings

- roots:                 # folders that hold your repos, comma-separated
- stop_at: 90                   # stop at this % of the weekly limit, your own use included
- default_mode: run             # run, or until-limit: no stop line, Claude Code's limit ends it (extra usage off)
- push_branches: never        # private (only to private GitHub repos), all, or never
- land_script:                  # full path of your own script that lands a branch and pushes it; empty: approved merges stay local
- max_open_branches: 3          # per repo: no new branch while this many await your answer
- require_guard: yes            # yes: if the guard isn't running, a run only writes briefs
- codex_bash:                   # Windows Codex package: absolute installed Git Bash path; BMU_BASH overrides it
- inbox_page:                   # your private inbox page on claude.ai, set by /burn-my-usage setup; empty: INBOX.md only
- inbox_page_id:                # that page's slug (a UUID), for the claude-artifacts tools; set by setup
- open_inbox: no                # yes: open that page in your browser when you start a run or ask for your inbox, if cards wait
- notify: no                    # yes: one notification when a run ends, saying how many cards wait for you
- end_of_week: 48               # hours before the weekly reset when jobs marked "end of week" may start
- ideas: yes                    # finish an emptied queue with a batch of ideas in ideas.md
- build_ideas: 0                # then build small ones before you say yes; at most this many wait for your review at once; 0: none
- issues: off                   # on: also work open issues with burn_label, by you or trusted authors
- burn_label: burn-ok
- trusted_issue_authors:        # GitHub logins besides your own, comma-separated

## Repos

Tiers decide where usage goes first. A repo not listed counts as `normal` if it has had a
commit in the last 60 days, else `low`. `skip` repos are never touched.

- high:
- low:
- skip:

## Notes for the run

Anything else a run should know: how to run a repo's tests, things to leave alone, your
conventions.
