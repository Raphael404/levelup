# 005 · Gap analysis

- **Status:** todo
- **Branch:** `feat/gap-analysis`
- **Capability:** gap analysis
- **Decisions:** D6

## Goal

List the skills missing for the goal, starting from the skill graph, with the
reason for each and a transfer hint; the user can add or remove skills.

## Approach

Pure `Levelup.Planning.Gap.analyse(graph, goal, known, adjustments)` →
`[%GapItem{}]`. Adjustments stored in `gap_adjustments` (`:add | :remove`).

## Steps

- [ ] required = goal skills ∪ ancestors
- [ ] known at target level → covered; below → `:level_up`
- [ ] sibling transfer detection
- [ ] user add/remove
- [ ] tests for each rule
