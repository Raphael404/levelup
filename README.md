# Levelup

Level up from the skills you have to the skills you need. Levelup takes your
current skills and a goal (a role, a project, a new stack, or your own words) and
gives you a learning path you can work through in short daily sessions, with an
AI advisor that keeps working even when the LLM doesn't.

![Profile page: progress, next session, advisor status and the skills you need](docs/images/profile.png)

**Stack: Elixir 1.17+ / OTP 27, Phoenix 1.7 with LiveView 1.0, Ecto with SQLite.**
Built for the Proxify hackathon "Go beyond your stack" (distance: far, home stack
TypeScript/React).

## What it does

| Capability | Where to see it | Code |
|---|---|---|
| **Skill profile**: skills, level, years, goal, daily time | *New profile* form | `Levelup.Profiles` |
| **Gap analysis** from the organisers' skill graph, with reasons; add or remove skills | "Skills you need" | `Levelup.Planning.Gap` |
| **Learning path** that never puts a skill before what it builds on | "Your path" | `Levelup.Planning.Path` |
| **Progress check**: sessions, next step, finish date, and what changed when the path changes | Side rail, step buttons, "How your path changed" | `Levelup.Planning` |
| **Agent feature**: path review, "why this order?" with a guarded reorder, free-text goals, on Claude or ChatGPT | "Review next 4 steps" / "Review whole path", "Question the order", model picker | `Levelup.Advisor`, `Levelup.LLM.Gateway` |

When the LLM is slow, failing, unconfigured or answers nonsense, every advisor
feature falls back to deterministic answers built from the same skill graph, and the
page says why. Try it with the **Simulate an LLM outage** switch on any profile page.

| The path, one mark per session | Questioning the order during a simulated outage |
|---|---|
| ![Learning path with session ticks and a fallback review](docs/images/path.png) | ![Advisor answer from the skill graph while the circuit breaker is open](docs/images/advisor.png) |

## Run it locally

Works on **macOS, Linux and Windows**. CI runs the full test suite on all three
on every push, and builds and starts the Docker image.

### Option 1: one script (needs Elixir)

Install Elixir 1.15+ (it brings Erlang):

| OS | Install | Then run |
|---|---|---|
| macOS | `brew install elixir` | `./run.sh` |
| Linux | your package manager, [asdf](https://asdf-vm.com) or [mise](https://mise.jdx.dev) | `./run.sh` |
| Windows | installer from <https://elixir-lang.org/install.html#windows> | double-click `run.cmd` |

The script installs dependencies and creates the database with a demo profile on
the first run, then starts the app on <http://localhost:4000>.

### Option 2: Docker (no Elixir needed)

```bash
docker compose up --build
```

Then open <http://localhost:4000>. Data lives in a Docker volume.

### Option 3: by hand

```bash
mix setup        # dependencies, database (with a demo profile), assets
mix phx.server   # http://localhost:4000
```

### LLMs: Claude and ChatGPT (optional)

The advisor works with **Anthropic (Claude)** and **OpenAI (ChatGPT)** models, and
with any OpenAI-compatible server such as Ollama. Without any key the app is fully
usable and the advisor runs on built-in rules. Set one or both keys in your shell
before starting (never commit them); Docker Compose passes them through.

```bash
# macOS / Linux
export ANTHROPIC_API_KEY=sk-ant-...
export OPENAI_API_KEY=sk-...
# Windows PowerShell
$env:ANTHROPIC_API_KEY = "sk-ant-..."
$env:OPENAI_API_KEY = "sk-..."
```

Pick the model in the advisor panel while the app runs: every model whose provider
has a key is selectable, and if the current one keeps failing the panel suggests
switching. Optional: `LEVELUP_LLM_PROVIDER` (`anthropic` or `openai`),
`LEVELUP_LLM_MODEL` (any model id) and `OPENAI_BASE_URL` (for example
`http://localhost:11434/v1` for a local Ollama, no key needed). See `.env.example`.

On Windows, SQLite comes as a precompiled library, so no C compiler is needed. If
your machine can't use it, `mix setup` tries to compile it and needs the Microsoft
C++ Build Tools; WSL 2 or Docker also work.

## Tests and checks

[![CI](https://github.com/Raphael404/levelup/actions/workflows/ci.yml/badge.svg)](https://github.com/Raphael404/levelup/actions/workflows/ci.yml)

CI runs on every push and pull request: lint (format, warnings as errors, credo),
unit and integration tests on Ubuntu, macOS and Windows, an assets build, and a
Docker build with a smoke test. Locally:

```bash
mix test         # ~110 tests, no network: the LLM is a Mox mock
mix precommit    # warnings as errors, format check, credo --strict, tests
```

## How it works

- `priv/data/skills.json` is the organisers' skill graph. A parent link is read as a
  prerequisite (Next.js → Node.js → JavaScript). Roles and projects are defined in
  `priv/data/goals.json` using only ids from that graph.
- The gap, the path order and the estimates are pure functions, tested rule by rule.
- `Levelup.LLM.Gateway` runs every model call in a supervised task with a timeout,
  retries transient errors, and opens a circuit breaker after repeated failures. It
  sends each call to the selected model's provider (`Levelup.LLM.Anthropic` or
  `Levelup.LLM.OpenAI`, both behind the `Levelup.LLM` behaviour).
- Model answers must be JSON in a stated shape; they are validated with embedded Ecto
  schemas, unknown skill ids are dropped, and a proposed reorder is only offered if it
  keeps every prerequisite.

More detail: the [wiki](https://github.com/Raphael404/levelup/wiki) (generated
from [docs/wiki/](docs/wiki/)) and [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). Decisions and their
commits: [.worklog/README.md](.worklog/README.md).

## How it was built

With coding agents, in a stack that was new to me. The agent setup lives in the repo:

- [AGENTS.md](AGENTS.md) and [CLAUDE.md](CLAUDE.md): rules for architecture, idiomatic
  Elixir, workflow and safety
- [.claude/](.claude/): slash commands (`/plan`, `/decision`, `/ship`, `/idiomatic`),
  skills (`elixir-idioms`, `liveview-patterns`, `llm-resilience`), subagents
  (`elixir-reviewer`, `test-writer`), a format-on-edit hook and permissions that block
  secrets, force-push and rebase
- [tasks/](tasks/): one task file per branch, written before the code, plus the roadmap
- [docs/CONVENTIONS.md](docs/CONVENTIONS.md): branches, Conventional Commits with
  `Decision: Dn` trailers, `--no-ff` merges

## Project layout

```
lib/levelup/          core: skills graph, profiles, planning, advisor, llm
lib/levelup_web/      LiveViews, components, router
priv/data/            skills.json (organisers), goals.json (curated goals)
test/                 mirrors lib/
tasks/                plans and task files
docs/                 architecture, conventions, the original challenge brief
```

## License

MIT, see [LICENSE](LICENSE).
