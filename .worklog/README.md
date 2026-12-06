# Work log

Record the decisions that shaped your solution, and why you made them. Pick real choices you had to weigh, not every small step. Judges and reviewers read this alongside your code, demo and agent files.

Each decision has an ID; commits that carry it out end with a `Decision: Dn` trailer
(`git log --grep="Decision: D4" --oneline`).

## About your build

| | |
|---|---|
| Stack you built in | Elixir 1.17 / OTP 27, Phoenix 1.7 + LiveView 1.0, Ecto + SQLite |
| Interface (API, CLI, UI, other) | Web UI (Phoenix LiveView) |
| Coding agent(s) and model(s) | Claude (Opus 5.5) as a cloud agent for setup and first build; Claude Code for later work |
| LLM used in the agent feature | Anthropic Claude or OpenAI ChatGPT (picked in the app; any OpenAI-compatible server) |
| Extensions built, if any | see "Anything else" |

## Decisions

### D1. Build in Elixir with Phoenix LiveView, not Rust

- **When:** day 1
- **Area:** architecture
- **Context:** distance "far" allowed Rust or Elixir. Home stack is TypeScript/React. Scoring rewards idiomatic code and an agent feature that survives LLM failures.
- **Options considered:** Rust (Axum + a separate UI or CLI); Elixir with Phoenix LiveView.
- **Choice:** Elixir + Phoenix LiveView.
- **Why:** OTP gives failure handling as a language feature (supervised tasks, timeouts, processes that crash alone), which is exactly what the LLM part is judged on. LiveView gives an interactive UI in the same language, so the whole app is one idiomatic codebase. Phoenix generators give a conventional layout from the first commit. Trade-off: a functional, process-based way of thinking that is new to me; Rust would have been "far" too but slower to iterate in five days.
- **Agent's role:** I asked the agent to compare both against the scoring rules; it recommended Elixir. I agreed and chose to make failure handling the centre of the demo.
- **Commits:** `1019761`, `3a4c776`
- **Looking back:** Same choice. Supervised tasks and `start_async` made the failure handling short and readable.

### D2. Agent rules in AGENTS.md, plans in tasks/, Claude Code config in the repo

- **When:** day 1
- **Area:** agent setup
- **Context:** I'm working in a stack I don't know, through a coding agent. The agent needs to know the house rules, and judges need to see how I worked.
- **Options considered:** a single CLAUDE.md with everything; tool-agnostic AGENTS.md plus a thin CLAUDE.md, with commands, skills, subagents and a format hook in `.claude/`, and task files in `tasks/`.
- **Choice:** the second. `AGENTS.md` holds the rules, `CLAUDE.md` imports it, and each unit of work is a task file in `tasks/` that names its branch and decisions.
- **Why:** rules stay readable by any agent; the `elixir-idioms` skill and `elixir-reviewer` subagent push the agent away from TypeScript habits, which is what "idiomatic" scoring needs; task files make the plan visible in git history. Trade-off: more files to keep in sync.
- **Agent's role:** I asked for rules on branches, commits, architecture and patterns, and a tasks folder for plans. The agent drafted them; I asked for the tasks folder and Claude Code conventions.
- **Commits:** `1019761`
- **Looking back:** Same. The idioms skill and reviewer agent caught TypeScript habits early; I'd add a pre-commit hook running `mix precommit` too.

### D3. SQLite through Ecto, no hard-coded secrets even in dev

- **When:** day 1
- **Area:** data, tooling
- **Context:** judges run the service locally on their own machines; the brief forbids keeping any secret in the repo.
- **Options considered:** PostgreSQL (Phoenix default); SQLite via `ecto_sqlite3`; no database (ETS/files).
- **Choice:** SQLite via Ecto. Dev/test `secret_key_base` comes from `SECRET_KEY_BASE` or is generated at boot, instead of the generated literal.
- **Why:** `mix setup && mix phx.server` works with no database server to install, on Windows too. Ecto keeps the code idiomatic (schemas, changesets, migrations) and would move to Postgres by changing the adapter. Trade-off: no concurrent writers at scale, which a single-user learning tool doesn't need.
- **Agent's role:** the agent generated the app with `mix phx.new --database sqlite3`, removed `dns_cluster`, added `credo`, `mox`, `req` and a `mix precommit` alias. I asked it to remove the generated secret literals.
- **Commits:** `3a4c776`
- **Looking back:** Same. Zero-setup local runs matter more here than Postgres features.

### D4. Read parent links as prerequisites; keep the graph in :persistent_term

- **When:** day 1
- **Area:** data, architecture
- **Context:** `skills.json` only has `parent_id` (e.g. Next.js → Node.js → JavaScript). Gap analysis and ordering need prerequisites, and every page reads the graph.
- **Options considered:** treat the tree as categories only and hand-write a separate prerequisite map; read `parent_id` as "learn the parent first". For storage: a GenServer holding the graph, an ETS table, or `:persistent_term`.
- **Choice:** parent = prerequisite (a parent is required at least at beginner level). Roles and projects are curated in `priv/data/goals.json` using only ids from the graph. The graph and goals load once at boot into `:persistent_term` through a child that returns `:ignore`.
- **Why:** the organisers' graph stays the single source of truth, which the brief asks for ("starting from the skill graph"). `:persistent_term` gives free concurrent reads for data that never changes, without a process to bottleneck on. A bad data file fails the boot instead of a request. Trade-off: some parent links are categories rather than true prerequisites (Jest under JavaScript), which only means a few extra beginner steps.
- **Agent's role:** I asked for a pure graph module with defensive handling of bad data; the agent added cycle cutting and dangling-parent handling. I asked it to replace an `acc ++ [x]` accumulation with prepend-and-reverse.
- **Commits:** `6fb2532`
- **Looking back:** Mostly. Some parents are categories (Jest under JavaScript); with more time I'd add an optional prerequisite override file.

### D5. Store the goal as a reference and edit skills as one nested form

- **When:** day 3
- **Area:** data
- **Context:** a profile needs skills (level, years), a goal that can be a role, project, stack or free text, and manual gap changes.
- **Options considered:** copy the goal's skill list onto the profile; store a reference (`goal_kind` + `goal_ref`) and resolve it through the catalog. For skills: separate add/remove endpoints; one changeset with `cast_assoc` and `sort_param`/`drop_param`.
- **Choice:** a reference for curated and stack goals, an embedded `custom_targets` list for free-text goals only; skills edited through `cast_assoc` in one form; gap adjustments as their own table with an upsert.
- **Why:** curated goals can improve without migrating data; validation stays in changesets (skill ids checked against the graph, duplicate skills caught before the unique index). `cast_assoc` with drop/sort params is the Phoenix 1.7 way to edit has-many rows in a LiveView form. Trade-off: a goal removed from `goals.json` would leave dangling references; `Profiles.goal/1` returns `:error` and the UI asks to pick a new goal.
- **Agent's role:** the agent proposed copying goals onto the profile; I preferred references so the catalog stays the source of truth. I asked it to pull the repeated skill-id validation into one helper, and credo's nesting warning made it split out `known_skill_ref?/1`.
- **Commits:** `bdb4c1e`
- **Looking back:** Same. References kept the catalog editable without migrations.

### D6. Gap analysis as explainable rules, with implied knowledge and sibling transfer

- **When:** day 3
- **Area:** architecture
- **Context:** the gap must start from the skill graph, be editable, and say *why* each skill is there. The challenge page also hints at "tell me what to skip because I already know it from another language".
- **Options considered:** ask the LLM for the gap; a set difference of goal skills minus known skills; explicit rules over the graph.
- **Choice:** a pure `Gap.analyse/4` with six rules: targets at their level, ancestors as beginner prerequisites, fluency in a child implies its ancestors, level comparison (`:level_up`), transfer from a known sibling, user add/remove. Every item carries a reason, target and current level, and which skill needs it.
- **Why:** deterministic and testable (one test per rule), works with no LLM, and the reasons make the UI explain itself. Transfer (React.js → Vue.js) is the "skip what you know" idea done honestly: it shortens a step instead of pretending it's free. Trade-off: siblings are a rough signal of similarity; the advisor can refine it.
- **Agent's role:** I set the rules; the agent wrote them as a reduce over an ordered requirement list and initially computed the requirements twice. I had it use `Enum.split_with/2` instead.
- **Commits:** `2a6de71`
- **Looking back:** Same. Sibling transfer is a rough signal; I'd let the advisor confirm or reject each transfer.

### D7. Order the path by "effective priority" instead of a plain topological sort

- **When:** day 3
- **Area:** architecture
- **Context:** the path must respect prerequisites, stay stable when rebuilt, and accept a reorder from the advisor without letting it break prerequisites.
- **Options considered:** Kahn's algorithm with a priority queue; let the LLM order everything and validate afterwards; sort by an effective priority where a prerequisite inherits the best priority of the skills that depend on it.
- **Choice:** the effective-priority sort in `Path.order/3`, plus `Path.violations/2` to explain a rejected order, and `Path.diff/2` (a Myers diff over shared ids) to say what moved.
- **Why:** one `Enum.sort_by/2` with a proof in the moduledoc, instead of a queue implementation; prerequisites slide up to just before the first skill that needs them, so a preferred order is followed as closely as is valid. A property-style test shuffles the preference 30 times and checks there are never violations. Trade-off: ancestors are recomputed per skill, fine for paths of tens of steps.
- **Agent's role:** I asked for Kahn's algorithm; while writing the path the agent noticed the forest shape makes the simpler sort correct and wrote down why. I kept it, and asked for the shuffle test to back the claim. Its first `diff/2` marked every shifted skill as moved; I asked for a diff that only reports the skill that actually moved.
- **Commits:** `4fbd998`
- **Looking back:** Same. The sort plus the shuffle test was simpler than a queue and easier to trust.

### D8. Sessions, history and revisions: progress survives any change to the path

- **When:** day 3
- **Area:** data
- **Context:** "Progress check" has to say when a step is done, what comes next, and what happens if the path changes. The challenge page also asks for paths that fit 20 minutes before standup and still work after a missed day.
- **Options considered:** regenerate steps from scratch on every change; keep steps and merge changes in, recording a revision with the diff.
- **Choice:** steps are split into sessions of the daily time budget (`log_session` completes a step on its last session). `replan/3` runs in one `Ecto.Multi`: finished steps stay as history, surviving open steps keep their progress, removed ones go, and a `Revision` stores added/removed/moved with a reason. Progress assumes one session a day, so a missed day moves the finish date instead of piling up work. Changes are broadcast over PubSub.
- **Why:** nothing the learner did is ever lost, and every change explains itself, which is what the demo needs to show. Trade-off: done steps for skills no longer in the goal stay visible as history; I think that's right for a learning log.
- **Agent's role:** I described the behaviour; the agent built the multi from reduces over the three step groups. Tests cover each replan rule and the missed-day maths.
- **Commits:** `4fbd998`
- **Looking back:** Same. I'd add per-session notes so the history shows what was learned, not only when.

### D9. One LLM gateway: supervised tasks, retries, circuit breaker, fault injection

- **When:** day 3
- **Area:** agent feature, architecture
- **Context:** judges score "how well your agent feature works, including when an LLM call fails". LLM calls can hang, rate-limit, error, or return garbage.
- **Options considered:** call the API from the advisor with Req's built-in retry; a GenServer that makes every call itself; a gateway process that only holds state while calls run in the caller through `Task.Supervisor`.
- **Choice:** `Levelup.LLM` behaviour (Anthropic provider via Req, Mox mock in tests) behind `Levelup.LLM.Gateway`. The GenServer owns breaker state, fault switch and a recent-calls log; each call runs in `Task.Supervisor.async_nolink` + `Task.yield/2` with a timeout, transient errors are retried with backoff, 3 failures open the breaker for 30 s, then one probe is allowed. Status changes go out over PubSub; every call emits telemetry.
- **Why:** this is what OTP is for: a hung request is killed, a crash stays in its task, and no caller waits on another. Req retries are off so the gateway sees every failure. Fault injection goes through the same code path as real failures, so the demo shows the real behaviour and tests cover it. Trade-off: breaker state is per node, fine for a single-node app.
- **Agent's role:** I asked for "timeouts, retries and a circuit breaker the OTP way". The agent first logged every non-success as a warning, including a missing key; I had it log only real failures. I asked for the fault switch so the demo can show outages on demand.
- **Commits:** `efac2cb`, `530635e`
- **Looking back:** Same. Next step would be per-feature timeouts (goal mapping is cheaper than a full review).

### D10. The app works without an API key

- **When:** day 3
- **Area:** agent feature, tooling
- **Context:** judges run the app locally and may not want to paste a key; the brief forbids storing secrets.
- **Options considered:** require `ANTHROPIC_API_KEY` to start; make the key optional and fall back to the deterministic engine.
- **Choice:** the key is read from the environment at runtime only. Without it the provider answers `{:error, :no_api_key}`, which the breaker ignores, and the advisor falls back. `.env.example` documents the variables; `.env` is git-ignored and denied to the agent.
- **Why:** every core capability works with zero setup, and the LLM is clearly an enhancement on top. Trade-off: the most impressive part of the demo needs a key, so the video is recorded with one.
- **Agent's role:** agreed with the agent's proposal; I added the permission rule that stops the agent reading `.env`.
- **Commits:** `efac2cb`
- **Looking back:** Same.

### D11. Advisor answers are validated contracts, and every feature has a fallback

- **When:** day 3
- **Area:** agent feature
- **Context:** the agent feature must visibly change the experience and keep working when the model fails or answers nonsense.
- **Options considered:** show the model's prose as is; let the model write the path; ask for JSON, validate it with embedded Ecto schemas, check it against the graph, and fall back to deterministic answers.
- **Choice:** three features (path review with per-step focus, exercise and skip hints; "why this order?" with an optional reorder; free-text goal → skills). Each prompt states the exact JSON shape; `Advisor.Output` extracts and casts it; unknown skill ids are dropped; a reorder is only offered if it has exactly the path's steps and `Path.violations/2` finds nothing, otherwise it is rejected with the reason. Functions return `{:ok, result}` or `{:fallback, result, reason}`, never a bare error.
- **Why:** the model adds what rules can't (tailored focus and exercises, arguing about order), but it can't break the path: prerequisites and the skill list stay the engine's job. Fallbacks are built from the same graph, so they are less personal but never wrong. Trade-off: some prompt tokens spent on the catalog for goal mapping.
- **Agent's role:** I asked for "an agent that argues about the order but can't break prerequisites". A test caught the keyword fallback matching "AI" inside "LangChain"; the agent switched to word-boundary matching. I asked it to replace a test that could silently skip with one that always runs.
- **Commits:** `a90f15a`
- **Looking back:** Same. I'd add streaming for the review so long answers appear progressively.

### D12. One profile page in demo order, with the outage switch on screen

- **When:** day 3
- **Area:** interface
- **Context:** the video must show all five capabilities in three minutes, and the failure handling is part of the score.
- **Options considered:** separate pages per capability (profile, gap, path, advisor); a JSON API plus a CLI; one LiveView page that reads top to bottom as profile → gap → path → advisor → history.
- **Choice:** one `ProfileLive.Show` page with a sticky side rail (goal, progress, next session, advisor status). LLM calls run in `start_async/3`; the page subscribes to path changes and gateway status over PubSub, so the "Simulate an LLM outage" select changes the banner live. Visual identity: a topographic-map palette and "session ticks", one mark per session, as the one memorable element.
- **Why:** the demo becomes one continuous flow without page jumps; a slow or failing model never freezes the page; viewers see the breaker, retries and fallbacks happen. Trade-off: a long page; the rail keeps the essentials in view.
- **Agent's role:** I asked for a UI that doesn't look like a generic admin panel. The agent wrote a design plan first (palette, type, the session-tick idea), then screenshotted the running app with a headless browser and fixed what it saw: skill names lowercased by `String.capitalize/1`, a squashed status dot, plural grammar, a one-column gap list.
- **Commits:** `85c3f46`
- **Looking back:** Same, refined later: data now loads once the live socket connects, so the first render shows skeleton cards instead of querying twice (chosen over `assign_async` per section, which would split one consistent page into independently loading parts); every action button shows a loading label.

### D13. Prove it runs on macOS, Linux and Windows

- **When:** day 3
- **Area:** tooling
- **Context:** judges run the service on their own machines, and I want it to work on all three systems without guesswork.
- **Options considered:** document the steps only; add start scripts per OS; a Docker image; CI that tests every OS.
- **Choice:** all of them: `run.sh` / `run.cmd`, a Docker release image with `docker compose up`, and a GitHub Actions matrix running `mix precommit` on Ubuntu, macOS and Windows plus a Docker build-and-start job. `.gitattributes` keeps LF so the format check passes on Windows.
- **Why:** a green matrix is evidence, not a promise. Docker covers machines without Elixir. Trade-off: macOS CI uses Homebrew's latest Elixir rather than a pinned version.
- **Agent's role:** I asked for the app to run on all three. Testing the release, the agent found two real bugs: production bound to IPv6 (`:eafnosupport` in containers), and seeding in one `eval` with migrations crashed. It fixed both before adding the scripts.
- **Commits:** see `git log --grep="Decision: D13"`. CI later caught flaky timings on slow runners (SQLite busy, async waits); fixed with a busy timeout and explicit waits.
- **Looking back:** Same.

### D14. Several LLM providers behind one behaviour, with a model picker

- **When:** day 3
- **Area:** agent feature
- **Context:** judges may have an OpenAI key and no Anthropic key, and a learner may want a cheaper or stronger model.
- **Options considered:** Anthropic only; one module per vendor SDK; one OpenAI-compatible provider next to Anthropic, chosen through config and a runtime selection.
- **Choice:** `Levelup.LLM.OpenAI` beside `Levelup.LLM.Anthropic`, a model catalogue in config (`{provider, id, label}`), the selected model held by the gateway, and a picker in the advisor panel that suggests switching when calls keep failing.
- **Why:** the behaviour made this one module and a config list; retries, breaker, validation and fallbacks apply unchanged. An OpenAI-compatible base URL also covers Ollama, so the advisor can run on a local model. Trade-off: the selection is per server run, not saved per learner.
- **Agent's role:** I asked for ChatGPT next to Claude and for users to change the model. The agent found that SQLite sandbox transactions made async database tests deadlock under load, which explained the earlier "Database busy" flakes; those tests now run serially.
- **Commits:** see `git log --grep="Decision: D14"`
- **Looking back:** Same.

## Anything else

**How it was built.** Rules, plan and first build were done with Claude as a cloud coding agent on day 3 (after kick-off), branch by branch with `--no-ff` merges, so commit times cluster on that day. Later work used Claude Code with the repo's `.claude/` setup; `tasks/` shows each plan before its code.

**Extensions:** free-text goals; skill transfer ("skip what you know"); daily sessions that survive missed days; path revision history; guarded advisor reorders; Claude or ChatGPT with an in-app model picker; LLM outage simulator; live updates across tabs; Markdown export; Docker and scripts for macOS, Linux and Windows.

**Known limitations.** Single user, no accounts; breaker state and model choice are per node; goals are hand-curated in `priv/data/goals.json`; estimates are rules of thumb.
