# AGENTS.md

Instructions for any coding agent working in this repository (Claude Code reads
this file through `CLAUDE.md`). Humans: start with `README.md`.

## What this project is

**Levelup** turns a developer's current skills and a goal (a role, a project or a
new stack) into a personal, step-by-step learning path that adapts as they go.
Built in **Elixir + Phoenix LiveView** for the Proxify "Go beyond your stack"
hackathon. The challenge brief is in `docs/CHALLENGE.md`.

The five core capabilities (all must work and be demoable):

| Capability | Where it lives |
|---|---|
| Skill profile | `Levelup.Profiles` |
| Gap analysis | `Levelup.Planning.Gap` (starts from `priv/data/skills.json`) |
| Learning path | `Levelup.Planning.Path` |
| Progress check | `Levelup.Planning` (`complete_step/1`, `replan/2`, revisions) |
| Agent feature | `Levelup.Advisor` on top of `Levelup.LLM` |

## Commands

```bash
mix setup                 # deps, database, assets
mix phx.server            # http://localhost:4000
mix test                  # full test suite (no network, LLM is mocked)
mix format                # always before committing
mix credo --strict        # idiomatic-code lint
mix precommit             # format check + compile warnings-as-errors + credo + tests
```

`mix precommit` must pass before every commit.

## Architecture rules

Full detail in `docs/ARCHITECTURE.md`. The short version:

1. **Contexts own business logic.** `lib/levelup/*` is the core. LiveViews in
   `lib/levelup_web/*` call context functions and render; they never touch
   `Repo` or build queries.
2. **Pure core, thin shell.** Graph, gap and path algorithms are pure functions
   over structs (no Repo, no processes). Persistence and side effects wrap them.
3. **The LLM is optional.** Every advisor feature has a deterministic fallback.
   The app must be fully usable with no API key and with the LLM failing.
4. **LLM output is untrusted input.** Decode JSON, validate with an embedded
   Ecto schema changeset, and check every skill id against the graph before use.
5. **No process without a reason.** Use a GenServer/Agent only for state that
   outlives a request (circuit breaker, fault injector). Use `Task.Supervisor`
   for concurrent or failure-isolated work.

## Elixir style (judged: "how idiomatic is the code")

- Pattern match in function heads instead of `if`/`cond` chains on struct fields.
- Return `{:ok, value} | {:error, reason}`; compose with `with`. Raise only for
  programmer errors (bang functions).
- Pipelines `|>` start with a value, not a function call with side effects.
- `Enum`/`Stream`/`Map` over manual recursion, unless recursion is clearer.
- Validation lives in `Ecto.Changeset`, never hand-rolled in LiveViews.
- `@moduledoc` on every public module, `@doc` + `@spec` on every public function.
- Structs with `@enforce_keys` for core data; `Ecto.Enum` for status fields.
- LiveView: `assign_async`/`start_async` for slow work, `stream/3` for lists that
  change, function components in `*_components.ex`, no business logic in
  `handle_event/3` beyond calling a context.
- Behaviours + `Mox` for anything that talks to the outside world.
- No `try/rescue` for control flow. Let it crash under a supervisor.

The `elixir-idioms` skill (`.claude/skills/elixir-idioms/SKILL.md`) has examples.

## Workflow

1. **Plan in `tasks/`.** Every piece of work starts as a task file
   (`tasks/NNN-short-name.md`, from `tasks/TEMPLATE.md`). Bigger designs go in
   `tasks/plans/`. Tick checkboxes as you go; set `Status: done` at the end.
2. **Decide out loud.** A real choice between options gets a decision entry in
   `.worklog/README.md` (`D1`, `D2`, …) in the same commit as the first code
   that carries it out.
3. **Branch, commit, merge** per `docs/CONVENTIONS.md`:
   - branches `feat/…`, `fix/…`, `chore/…`, `docs/…`, `test/…`, `refactor/…`
   - Conventional Commits subjects, `Decision: Dn` trailer when applicable
   - merge to `main` with `--no-ff`; never squash, rebase or force-push
   - the repository owner is the only commit author: no `Co-Authored-By:`
     trailers or "Generated with" lines for agents
4. **Test first for the core.** Pure modules get unit tests before or with the
   code. LiveViews get at least one happy-path test.
5. **Review.** Before merging, run the `elixir-reviewer` agent on the diff.

## Safety

- **Never commit secrets.** No keys, tokens or `.env` values in code, logs, tests,
  fixtures or the database. API keys (`ANTHROPIC_API_KEY`, `OPENAI_API_KEY`)
  are read at runtime only (`config/runtime.exs`).
- Never log prompts with user data at `:info` or above.
- No client code or client data anywhere. Demo data is fictional.
- Don't edit `docs/CHALLENGE.md` or `docs/STACK_TIERS.md` (organiser files).
