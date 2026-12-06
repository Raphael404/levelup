# 006 · Learning path and progress

- **Status:** todo
- **Branch:** `feat/path-and-progress`
- **Capability:** learning path, progress check
- **Decisions:** D7, D8

## Goal

Show an ordered path of steps that respects prerequisites, fits the daily time
budget, tracks progress, and explains what changed when it's rebuilt.

## Approach

- Pure `Levelup.Planning.Path.build/3` (Kahn's algorithm, estimates, sessions).
- `steps` table with status; `path_revisions` with a diff map and reason.
- `Levelup.Planning.replan/2` keeps statuses of surviving steps and records the diff.
- `next_step/1`, `start_step/1`, `complete_step/1`, `skip_step/1`, `progress/1`.

## Steps

- [ ] topological order with deterministic tie-break
- [ ] estimates (new / level-up / transfer) and sessions
- [ ] persistence and status transitions
- [ ] replan + diff + revisions
- [ ] tests
