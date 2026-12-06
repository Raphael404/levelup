# 003 · Skill graph and goals

- **Status:** todo
- **Branch:** `feat/skill-graph`
- **Capability:** gap analysis (foundation)
- **Decisions:** D4

## Goal

Load the organisers' `skills.json` and our `goals.json` once at boot and query
them fast: lookup, search, ancestors, children, siblings, depth.

## Approach

- `Levelup.Skills.Skill` struct, `Levelup.Skills.Graph` pure struct + functions.
- `Levelup.Skills.Goal` struct (`kind: :role | :project | :stack`).
- `Levelup.Skills.Loader` (Task-style child) puts graph + goals in `:persistent_term`.
- `Levelup.Skills` context: `get/1`, `search/1`, `ancestors/1`, `goals/0`, `goal_for_stack/1`.

## Steps

- [ ] Graph struct + `from_list/1`, `ancestors/2`, `siblings/2`, `depth/2`
- [ ] handle dangling parents and cycles defensively
- [ ] `priv/data/goals.json` with roles and projects (only ids from the graph)
- [ ] loader in the supervision tree
- [ ] unit tests
