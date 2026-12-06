# 012 · Long reviews cut off mid-answer

- **Status:** done
- **Branch:** `fix/advisor-truncated-answers`
- **Capability:** agent feature
- **Decisions:** none

## Goal

A review of a long path comes back from the model whole, and when an answer
is cut off anyway the UI and the logs say so, instead of "didn't match the
expected format".

## Approach

The review asks for a focus and an exercise per step but had a fixed
1,500-token budget, so a 12-step path ran out mid-JSON and the parser
rejected it. `Prompts.review_tokens/1` scales the budget with the number of
steps (1,500 to 6,000). Providers map the stop signal (`stop_reason:
max_tokens`, `finish_reason: length`) to `{:error, :truncated}`.
`Advisor.Output` logs which check failed, never the model's text.

## Steps

- [x] token budget per step count, with doctests
- [x] `:truncated` error in both providers and `LLM.describe/1`
- [x] rejection reason logged by `Advisor.Output`
- [x] tests for providers, budget and output parsing
- [x] `mix precommit` green
