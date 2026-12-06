# 013 · Faster path review

- **Status:** done
- **Branch:** `perf/review-next-steps`
- **Capability:** agent feature
- **Decisions:** none

## Goal

"Review my path" answers in a few seconds instead of about 12 on a 12-step
path.

## Approach

Answer time grows with answer length, and the review wrote a focus and an
exercise for every open step. `Advisor.review/1` now asks for notes on the
next four open steps only; the remaining steps go to the model by name, so
the summary still covers the whole path. Notes are stored per step, so later
steps get theirs when a later review reaches them. Notes for steps outside
the window are dropped like any other unknown skill.

## Steps

- [x] review window in `Levelup.Advisor`, `Prompts.review/4` with later steps as names
- [x] test: notes beyond the window are dropped, later steps are in the prompt
- [x] docs: architecture, wiki
- [x] `mix precommit` green
