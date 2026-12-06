---
description: Append a decision entry (Dn) to the work log
argument-hint: <decision title>
---

Record a decision in `.worklog/README.md`: $ARGUMENTS

1. Find the highest existing `### Dn.` heading and use the next number.
2. Append a block under `## Decisions` using the template at the top of the file:
   When (day 1–5), Area, Context, Options considered (at least two), Choice,
   Why (including the trade-off accepted), Agent's role (what I asked you, where
   I steered or overruled), Commits (leave as `pending` for now), Looking back
   (leave as `-` until the end).
3. Keep it short: a few lines per field. No names or personal details.
4. Tell me the new ID so commits that carry it out get a `Decision: Dn` trailer.
