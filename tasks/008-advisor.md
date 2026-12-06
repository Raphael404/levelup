# 008 · Advisor

- **Status:** done
- **Branch:** `feat/advisor`
- **Capability:** agent feature
- **Decisions:** D11

## Goal

The LLM changes the experience in three ways (review the path, argue about the
order, understand a free-text goal) and degrades to deterministic answers.

## Steps

- [x] embedded schemas for review / challenge / goal responses
- [x] `review/2`, `challenge/3`, `interpret_goal/1` with fallbacks
- [x] guarded reorder: reject moves that break prerequisites
- [x] tests with Mox (valid, malformed, hallucinated ids, outage)
