---
description: Write a task file in tasks/ for a feature before any code is written
argument-hint: <feature or problem>
---

Plan the work for: $ARGUMENTS

1. Read `AGENTS.md`, `docs/ARCHITECTURE.md` and the open task files in `tasks/`
   so the plan fits what exists.
2. Pick the next free number `NNN` and create `tasks/NNN-<kebab-name>.md` from
   `tasks/TEMPLATE.md`. Fill in:
   - **Goal**: one or two sentences, user-visible outcome.
   - **Capability**: which of the five core capabilities (or "extension").
   - **Approach**: modules and functions to add or change, in Elixir terms.
   - **Steps**: small checkboxes, each one commit-sized. Tests are steps too.
   - **Decisions**: any real choice between options. If there is one, also
     draft the entry for `.worklog/README.md` (but don't commit yet).
   - **Branch**: `<type>/<kebab-name>` per `docs/CONVENTIONS.md`.
3. If the design is bigger than one screen, put it in `tasks/plans/` and link it.
4. Show me the task file and wait for my go-ahead before writing code.
