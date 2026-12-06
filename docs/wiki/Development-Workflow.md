# Development workflow

Levelup was built with coding agents in a stack that was new to its author. The
agent setup is part of the repository.

## Agent files

| File | Purpose |
|---|---|
| `AGENTS.md` | rules for any agent: architecture, idiomatic Elixir, workflow, safety |
| `CLAUDE.md` | imports `AGENTS.md`, adds Claude Code specifics |
| `.claude/commands/` | `/plan`, `/decision`, `/ship`, `/idiomatic` |
| `.claude/skills/` | `elixir-idioms`, `liveview-patterns`, `llm-resilience` |
| `.claude/agents/` | `elixir-reviewer`, `test-writer` subagents |
| `.claude/settings.json` | permissions (no secrets, force-push or rebase), format hook, no co-author lines |

## Planning

Every piece of work starts as a task file in `tasks/` (from `tasks/TEMPLATE.md`)
naming its branch and decisions. Larger designs go in `tasks/plans/`.

## Branches and commits

- Branches: `feat/`, `fix/`, `refactor/`, `test/`, `docs/`, `chore/`, `ci/`
- Commits: Conventional Commits, `<type>(<scope>): <summary>`
- Decisions get an ID in `.worklog/README.md`; commits that carry one out end
  with `Decision: Dn`
- Merge with `git merge --no-ff`; never squash, rebase or force-push
- The repository owner is the only commit author

## Definition of done

Task file ticked, `mix precommit` green, decision logged, reviewer agent run,
merged with `--no-ff`.
