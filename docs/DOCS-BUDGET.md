# Docs budgets: what recurring check 5 measures, and why these numbers

Recurring check 5 reviews every Markdown file in each repo, and above all the instruction files
agents load at the start of every session. `skills/burn-my-usage/scripts/docs-budget.sh` does
the measuring. It's read-only, and prints numbers and paths, never what a file says. This note
records where each budget comes from, so a user can judge them and change them.

## What the evidence says

- **Length alone hasn't been shown to make agents miss a rule.** A factorial study of 1,650
  Claude Code sessions varied a CLAUDE.md from 25 to 500 lines and found no detectable effect
  on following one simple rule. Bayes factors support a true null. The rule was a single
  trivial annotation, so this says little about files packed with many rules (McMillan 2026).
- **Context files cost more and help little.** On two benchmarks, files written by an agent's
  own init command lowered success slightly. Developer-written files raised it slightly, but
  not significantly. Both raised steps and cost, LLM-written files by 20 to 23%. Length didn't
  correlate with success. The authors advise keeping files to what the repository doesn't
  already say (Gloaguen et al. 2026).
- **The number of instructions matters.** Across 20 models, accuracy fell steadily as the count
  of simultaneous instructions rose. The best reached 68% at 500 (Jaroslawicz et al. 2025).
  Practitioners put the usable budget at around 150 to 200 instructions, some of which the
  agent's own system prompt already uses.
- **Common faults are known.** In 100 popular repositories, 91 instruction files had at least
  one of six smells: context bloat (200 lines or more), lint leakage, skill leakage, blind
  references, init fossilization and conflicting instructions. Detectors for these were 82 to
  93% precise, except conflicts at 57% (dos Santos et al. 2026). Step 3 of the check reads for
  these, and step 4 challenges what it finds.

So the budgets below rest on the agents' own limits, where content is lost or refused, and on
cost. None of them claims an adherence cliff that the research doesn't show.

## Budgets

| What | Warn | Error | Source |
|---|---|---|---|
| Each file loaded at startup | over 200 lines | | Claude Code's recommended length, with a startup warning above it |
| Everything loaded at startup, per agent | over 32,768 bytes (about 8,000 tokens) | Codex's project files over its cap (32 KiB unless raised) | Codex stops loading project instruction files at `project_doc_max_bytes` |
| Memory index | over 160 lines or 20,000 bytes | over 200 lines or 25,000 bytes | Claude Code loads the first 200 lines or 25KB of `MEMORY.md` and drops the rest |
| Instruction file below the root, or a rule with `paths:` | | over 40,000 characters | Claude Code loads that much of an on-demand file (200K window) and tells the agent to read the rest |
| Any other Markdown file | over 100,000 bytes | over 256,000 bytes | A read returns at most 25,000 tokens; a whole file over 256 KB is refused |

The memory byte limit uses 25,000 and the read limit 256,000: the docs don't say whether KB
means 1,000 or 1,024, and the smaller reading is the safe one. On-demand files are measured in
bytes, which are never fewer than characters.

The line and directive counts on the `load` lines are reported, not judged. They show the
trend from one run to the next, and nobody has published a threshold for them that holds.

## What the script counts as loaded at startup

- **Claude Code**, default setting: the user's `~/.claude/CLAUDE.md` and rules; the repo's
  `CLAUDE.md`, `CLAUDE.local.md` and `.claude/CLAUDE.md`, or `AGENTS.md` and
  `.claude/AGENTS.md` when it has none of those; rule files without `paths:`; and every
  `@import` in those, four hops deep. An import counts only when its target has a file
  extension, so a package name such as `@scope/name` isn't taken for one.
- **Codex**: `$CODEX_HOME/AGENTS.md` (or `AGENTS.override.md`) and the repo's root `AGENTS.md`
  (or its override). Codex doesn't follow imports. Fallback file names set in the user's Codex
  config aren't read.

It doesn't measure the agent's system prompt, tool definitions, MCP servers or skill
descriptions. Those depend on the user's settings, and `/context` in Claude Code shows them
exactly. Skill bodies get the doc budgets only: no cut-off for them is published.

## What it never does

It doesn't change files, run what a doc describes, or read the agent's session store. A
`--memory` path under the session store is refused. Links are checked for their file only,
not for the heading after `#`. URLs aren't fetched.

## Sources

- Claude Code docs, "How Claude remembers your project": https://code.claude.com/docs/en/memory
- Claude Code docs, tools reference (Read limits): https://code.claude.com/docs/en/tools-reference
- OpenAI Codex, custom instructions with AGENTS.md: https://developers.openai.com/codex/guides/agents-md
- McMillan, "Instruction Adherence in Coding Agent Configuration Files" (2026): https://arxiv.org/abs/2605.10039
- Gloaguen et al., "Evaluating AGENTS.md" (2026): https://arxiv.org/abs/2602.11988
- Jaroslawicz et al., "How Many Instructions Can LLMs Follow at Once?" (2025): https://arxiv.org/abs/2507.11538
- dos Santos et al., "Configuration Smells in AGENTS.md Files" (2026): https://arxiv.org/abs/2606.15828
