# Architecture

```
                ┌───────────────────────── LevelupWeb (LiveView) ─────────────────────────┐
                │  HomeLive   ProfileLive.Form   ProfileLive.Show (gap · path · advisor)    │
                └──────────────┬───────────────────────┬────────────────────┬─────────────┘
                               │                       │                    │
                     Levelup.Profiles          Levelup.Planning       Levelup.Advisor
                     (Ecto: profiles,          (gap, path, progress,   (review, challenge,
                      profile skills)           revisions)              interpret goal)
                               │                       │                    │
                               └──────── Levelup.Skills (graph + goals, pure, boot-loaded)
                                                                            │
                                                                     Levelup.LLM.Gateway
                                                          (Task.Supervisor · timeout · retry ·
                                                           circuit breaker · fault injection)
                                                                            │
                                                         Levelup.LLM behaviour → Anthropic | OpenAI | Mock
```

## Core ideas

### 1. The skill graph is the source of truth

`priv/data/skills.json` (from the organisers) is a forest: each skill has an
optional `parent_id`. We read a parent link as **"learn the parent first"**:
Next.js → Node.js → JavaScript. The graph is loaded once at boot into
`:persistent_term` (read-heavy, never changes at runtime).

Goals live in `priv/data/goals.json`: roles and projects map to lists of skill
ids with a target level. A "new stack" goal is any skill from the graph. A free
text goal is mapped to skill ids by the advisor, with a keyword fallback.

### 2. Gap analysis is a pure function

```
required  = goal skills ∪ their ancestors
gap       = required − skills known at the target level
          + skills the user added − skills the user removed
```

Each gap item says **why** it's there (`:missing`, `:level_up`, prerequisite of
X) and whether a known skill **transfers** to it (a sibling under the same
parent, such as React.js → Vue.js), which halves its estimate.

### 3. The path is a topological order

Gap skills are sorted with Kahn's algorithm over parent → child edges, ties
broken by goal order. Each step gets an estimate and is split into sessions of
the user's daily time budget (default 20 minutes).

### 4. Progress and replanning keep history

Steps carry a status (`pending → in_progress → done | skipped`). Whenever the
path is rebuilt (goal changed, skill added/removed, advisor reorder), the new
path keeps the status of every step that survives, and a `PathRevision` row
stores the diff (added, removed, moved) and the reason. The UI shows it.

### 5. The LLM is an enhancement, never a dependency

`Levelup.Advisor` asks the LLM to:

- **review** the path: focus, exercise and skip suggestions for the next four open steps (short answers, short waits);
- **answer challenges** ("why X before Y?") and optionally propose a reorder;
- **interpret** a free-text goal into graph skill ids.

Every response is decoded and validated with embedded Ecto schemas; unknown skill
ids are dropped and reorders that break prerequisites are rejected. If anything
fails (no key, timeout, HTTP error, malformed JSON, circuit open), the advisor
returns a **deterministic fallback** and the UI says so. Nothing crashes.

`Levelup.LLM.Gateway` runs every call in a `Task.Supervisor` child with a
timeout, retries transient errors with backoff, and trips a circuit breaker
after repeated failures. It also holds the selected model: models are listed in
config as `{provider, id, label}` (`Levelup.LLM.Models`), and each call goes to
that provider's module (Anthropic or any OpenAI-compatible API). A fault injector (UI toggle "Simulate LLM outage")
forces each failure mode for the demo and for tests.

## Supervision tree

```
Levelup.Supervisor (one_for_one)
├── LevelupWeb.Telemetry
├── Levelup.Repo
├── Phoenix.PubSub
├── Levelup.Skills.Catalog       (loads graph + goals into :persistent_term, then :ignore)
├── Task.Supervisor (Levelup.LLM.TaskSupervisor)
├── Levelup.LLM.Gateway          (GenServer: breaker state + fault mode)
└── LevelupWeb.Endpoint
```
