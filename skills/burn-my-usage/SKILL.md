---
name: burn-my-usage
description: 'Turns spare weekly usage into review-ready work across local repositories while the user is away. Uses isolated branches, tests, review and an inbox of decisions; never deploys or publishes and stops when usage is unavailable. Use for "burn my usage", "burn my tokens", "use up my usage", "spend my spare usage", "end of week run", or "work on my repos while I''m away". Supports setup, plan, until-limit (no stop line: run until Claude Code''s usage limit, then wrap up), inbox, status and stop modes. Also for "wishlist X" or "add X to my burn wishlist": wish mode adds one line to the wishlist for the next run and starts nothing. Also for the user''s own standing jobs, done on a schedule or saved for the end of the week: "add a burn job: X every fortnight", "what are my burn jobs". And for using every session until the weekly limit: "burn all my sessions", "burn the whole week". Not for checking usage numbers, shopping wishlists or cron jobs.'
license: MIT
compatibility: Claude Code 2.1.295 or later with bash 3.2 and git; Codex native unattended runtime acceptance remains blocked.
---

# Burn my usage

Read the [shared workflow](workflow.md) and the applicable host binding:
[Claude Code](hosts/claude-code.md) or [Codex](hosts/codex.md). The host binding
defines session identity, command arguments and runtime gates; it does not grant authority
beyond the user's instructions or the shared workflow. If the host is unknown, stop.
A request to put something on the wishlist ("wishlist X") is `wish` mode: it adds one line
and never starts a run. A request to add or list the user's own burn jobs is `job` mode, which
never starts one either. A request to burn every session or the whole week is `week` mode: it says what
the user has to type, and starts nothing.

Codex mutation is blocked until its native guard and usage tests are accepted. Do not
install or change host settings as part of selecting this skill.
