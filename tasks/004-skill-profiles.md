# 004 · Skill profiles

- **Status:** todo
- **Branch:** `feat/skill-profiles`
- **Capability:** skill profile
- **Decisions:** D5

## Goal

Store a user's skills (level, years of experience), their goal and their daily
time budget.

## Approach

- `profiles`: name, goal_kind, goal_ref, goal_text, daily_minutes.
- `profile_skills`: profile_id, skill_id, level (`Ecto.Enum` beginner…expert), years.
- `Levelup.Profiles` context with changesets; skill ids validated against the graph.

## Steps

- [ ] migrations + schemas + changesets
- [ ] context CRUD, `put_skill/2`, `remove_skill/2`, `change_goal/2`
- [ ] fictional seed profile
- [ ] tests
