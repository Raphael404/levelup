# 008 · Advisor

- **Status:** todo
- **Branch:** `feat/advisor`
- **Capability:** agent feature
- **Decisions:** D11

## Goal

The LLM changes the experience in three ways (review the path, argue about the
order, understand a free-text goal) and degrades to deterministic answers.

## Steps

- [ ] embedded schemas for review / challenge / goal responses
- [ ] `review/2`, `challenge/3`, `interpret_goal/1` with fallbacks
- [ ] guarded reorder: reject moves that break prerequisites
- [ ] tests with Mox (valid, malformed, hallucinated ids, outage)
