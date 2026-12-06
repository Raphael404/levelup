# 003 · Skill graph and goals

- **Status:** done
- **Branch:** `feat/skill-graph`
- **Capability:** gap analysis (foundation)
- **Decisions:** D4

## Goal

Load the organisers' `skills.json` and our `goals.json` once at boot and query
them fast: lookup, search, ancestors, children, siblings, depth.

## Approach

- `Levelup.Skills.Skill` struct, `Levelup.Skills.Graph` pure struct + functions.
- `Levelup.Skills.Goal` struct (`kind: :role | :project | :stack`).
- `Levelup.Skills.Catalog` (Task-style child) puts graph + goals in `:persistent_term`.
- `Levelup.Skills` context: `get/1`, `search/1`, `ancestors/1`, `goals/0`, `goal_for_stack/1`.

## Steps

- [x] Graph struct + `from_list/1`, `ancestors/2`, `siblings/2`, `depth/2`
- [x] handle dangling parents and cycles defensively
- [x] `priv/data/goals.json` with roles and projects (only ids from the graph)
- [x] loader in the supervision tree
- [x] unit tests
