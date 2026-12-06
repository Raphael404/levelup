# 014 · Choose how much the review covers

- **Status:** done
- **Branch:** `feat/review-scope`
- **Capability:** agent feature
- **Decisions:** none

## Goal

The learner picks a fast review of the next four steps or a slower review
of the whole path.

## Approach

`Advisor.review/2` takes a scope, `:next` (default) or `:all`. The path
section shows two buttons; the whole-path one appears only when more than
four steps are open. The button in flight shows the spinner and the pending
box says which review is running.

## Steps

- [x] `Advisor.review/2` with `:next | :all`
- [x] two buttons with their own loading state
- [x] LiveView test: each button sends the matching prompt
- [x] docs: README, architecture, wiki
- [x] `mix precommit` green
