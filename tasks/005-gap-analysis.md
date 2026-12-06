# 005 · Gap analysis

- **Status:** done
- **Branch:** `feat/gap-analysis`
- **Capability:** gap analysis
- **Decisions:** D6

## Goal

List the skills missing for the goal, starting from the skill graph, with the
reason for each and a transfer hint; the user can add or remove skills.

## Approach

Pure `Levelup.Planning.Gap.analyse(graph, goal, known, adjustments)` →
`[%GapItem{}]`. Adjustments stored in `gap_adjustments` (`:add | :remove`).

## Notes

Two rules were added while writing tests: fluency in a child implies its
ancestors, and a goal target that is also a prerequisite keeps the higher level.

## Steps

- [x] required = goal skills ∪ ancestors
- [x] known at target level → covered; below → `:level_up`
- [x] sibling transfer detection
- [x] user add/remove
- [x] tests for each rule
