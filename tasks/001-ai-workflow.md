# 001 · AI workflow setup

- **Status:** done
- **Branch:** `chore/ai-workflow`
- **Capability:** tooling
- **Decisions:** D1, D2

## Goal

Before any code: rules for agents and humans (architecture, style, branches,
commits), Claude Code configuration, and a place to plan work.

## Steps

- [x] `AGENTS.md` (tool-agnostic rules) and `CLAUDE.md` importing it
- [x] `docs/CONVENTIONS.md` (branches, commits, layout, definition of done)
- [x] `docs/ARCHITECTURE.md` (contexts, data flow, supervision tree)
- [x] `.claude/settings.json`: permissions (deny secrets, force-push, rebase) and format hook
- [x] `.claude/commands/`: `/plan`, `/decision`, `/ship`, `/idiomatic`
- [x] `.claude/skills/`: `elixir-idioms`, `liveview-patterns`, `llm-resilience`
- [x] `.claude/agents/`: `elixir-reviewer`, `test-writer`
- [x] `tasks/` with template, roadmap and task files 001–010
- [x] Starter kit files moved: `docs/CHALLENGE.md`, `docs/STACK_TIERS.md`, `priv/data/skills.json`
- [x] Decision log started (D1 stack, D2 workflow)
