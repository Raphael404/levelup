@AGENTS.md

## Claude Code specifics

- Slash commands live in `.claude/commands/`:
  - `/plan <feature>`: write a task file in `tasks/` before coding.
  - `/decision <title>`: append a decision entry to `.worklog/README.md`.
  - `/ship`: run `mix precommit`, then commit with the right type and trailers.
  - `/idiomatic <path>`: review a file against the Elixir idioms and fix it.
- Skills in `.claude/skills/`: `elixir-idioms`, `liveview-patterns`,
  `llm-resilience`. Load the matching skill before writing that kind of code.
- Subagents in `.claude/agents/`: `elixir-reviewer` (read-only review of a diff),
  `test-writer` (ExUnit tests for a module).
- A PostToolUse hook formats every edited `.ex`, `.exs` and `.heex` file.
- When unsure how something is done in Elixir, say so and look at how Phoenix or
  Ecto itself does it (in `deps/`) rather than translating a TypeScript habit.
- Keep answers and commit messages short. Explain Elixir idioms briefly when you
  introduce one: the human owner is learning this stack.
