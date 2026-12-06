# Architecture

```
LiveView pages ─┬─ Levelup.Profiles    skills, levels, years, goal, time
                ├─ Levelup.Planning    gap, path, progress, revisions (Ecto.Multi)
                └─ Levelup.Advisor     review, challenge, goal mapping
                        │
                        └─ Levelup.LLM.Gateway  timeout · retry · breaker · faults
                                 └─ Levelup.LLM behaviour → Anthropic | OpenAI | Mox mock
All of them read Levelup.Skills: the skill graph and goals, loaded once at boot.
```

## Rules the code follows

1. **Contexts own business logic.** LiveViews call a context and render.
2. **Pure core, thin shell.** Gap, ordering and estimates are pure functions over
   structs; persistence wraps them.
3. **The LLM is optional.** Every advisor feature has a deterministic fallback.
4. **LLM output is untrusted.** Decoded, validated with embedded Ecto schemas,
   checked against the graph.
5. **Processes only for runtime state.** `:persistent_term` for the read-only
   graph, a GenServer for breaker state, `Task.Supervisor` for calls.

## Supervision tree

```
Levelup.Supervisor (one_for_one)
├── LevelupWeb.Telemetry
├── Levelup.Skills.Catalog      loads graph + goals, then :ignore
├── Levelup.Repo                SQLite
├── Ecto.Migrator
├── Phoenix.PubSub              path and LLM status updates
├── Task.Supervisor             LLM calls
├── Levelup.LLM.Gateway         breaker, fault switch, selected model
└── LevelupWeb.Endpoint
```

## Data

| Table | Holds |
|---|---|
| `profiles` | name, goal reference, custom goal text and targets, daily minutes |
| `profile_skills` | skill id, level, years |
| `gap_adjustments` | skills added to or removed from the gap |
| `steps` | the path: order, estimate, sessions, status, focus, exercise |
| `path_revisions` | what changed on each rebuild, and why |

Skills and goals are files: `priv/data/skills.json` (from the organisers) and
`priv/data/goals.json` (curated, only ids from the graph).
