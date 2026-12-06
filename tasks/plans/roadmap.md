# Roadmap

Deadline: **Wed 9 Dec, 09:00 CET**. Target: everything merged by Tue 8 Dec evening,
Wednesday morning only for the video and the form.

## Scoring, and what we do about it

| Judges look at | Our answer |
|---|---|
| All five capabilities on screen | One profile page that shows profile → gap → path → progress → advisor in order, so the demo is one continuous flow |
| Idiomatic code in the chosen stack | Contexts, pure core, pattern matching, `with`, changesets, `start_async`, behaviours + Mox, `credo --strict` |
| Agent feature works, also when the LLM fails | Gateway with timeout, retry, circuit breaker; validated output; deterministic fallback; outage simulator in the UI |
| Agent practice (logs, config) | `AGENTS.md`, `.claude/` (commands, skills, agents, hook), task files, decision log linked to commits |
| Tie-break: extensions | Free-text goals, skill transfer ("skip it, you know React"), daily time budget, path revision history, Markdown export, outage simulator |

## Order of work

1. **001 AI workflow**: rules, Claude Code config, task files (this commit).
2. **002 Scaffold**: `mix phx.new` with SQLite, credo, mox, `mix precommit`.
3. **003 Skill graph**: load `skills.json` + `goals.json`, ancestors, siblings.
4. **004 Profiles**: Ecto schemas, context, changesets.
5. **005 Gap analysis**: pure `Gap.analyse/3`, user adjustments.
6. **006 Path and progress**: topological order, estimates, sessions, step status,
   replanning with diff and revisions.
7. **007 LLM gateway**: behaviour, Anthropic provider, Task.Supervisor,
   timeout, retry, breaker, fault injection, telemetry.
8. **008 Advisor**: review, challenge (with guarded reorder), goal
   interpretation; embedded-schema validation; fallbacks.
9. **009 UI**: home, profile form, profile page (gap · path · advisor), outage toggle.
10. **010 Submission**: README, decision log pass, demo script, session-log export.

## Demo script (≤ 3 min)

1. 0:00 Problem in one sentence, open Levelup.
2. 0:15 **Skill profile**: create "Frontend lead", add TypeScript/React/Node with
   levels and years, goal "AI Engineer".
3. 0:45 **Gap analysis**: missing skills with reasons; remove one, add one.
4. 1:10 **Learning path**: ordered steps, estimates, "skip: you know X" transfer.
5. 1:30 **Progress check**: mark done, next step updates; change the goal and
   show the path diff.
6. 2:00 **Agent feature**: advisor review, ask "why Python before RAG?", accept a
   reorder; then flip "Simulate LLM outage" → banner, app keeps working.
7. 2:45 Close: stack, tests, agent setup.
