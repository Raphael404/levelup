---
name: llm-resilience
description: How LLM calls are made safely in this repo (gateway, timeouts, retries, circuit breaker, validation, fallbacks). Use before touching Levelup.LLM or Levelup.Advisor.
---

# LLM resilience rules

The judges score "how well your agent feature works, including when an LLM call
fails". Every rule below exists for that.

## Call path

```
Advisor.review/2
  └─ LLM.Gateway.complete/2          # never call a provider directly
       ├─ fault injector check        # demo / test failure modes
       ├─ circuit breaker check       # {:error, :circuit_open} fast
       └─ Task.Supervisor.async_nolink + Task.yield(timeout) || Task.shutdown
            └─ provider.complete/2   # Levelup.LLM behaviour (Anthropic | Mock)
```

## Rules

1. **Never call a provider from LiveView or the Advisor directly.** Go through
   `Levelup.LLM.Gateway`.
2. **Every call has a timeout** and runs in a supervised task, so a hung HTTP
   request can't take down a LiveView.
3. **Retry only transient errors** (`:timeout`, HTTP 429/5xx), with exponential
   backoff and a small cap. Never retry validation errors.
4. **The circuit breaker** opens after 3 consecutive failures and half-opens
   after a cool-down. While open, callers get `{:error, :circuit_open}` at once.
5. **Treat output as untrusted.** Extract the JSON object, `Jason.decode/1`, cast
   with an embedded schema changeset, then drop skill ids not in the graph and
   reject reorders that break prerequisites.
6. **Always have a fallback.** Advisor functions return
   `{:ok, result}` or `{:fallback, deterministic_result, reason}`, never a bare
   error. The UI shows a banner with the reason.
7. **No secrets in logs.** Log the error reason and duration, never the API key,
   and never full prompts at `:info`.
8. **Test every failure mode with Mox:** timeout, HTTP 500, 429 then success,
   malformed JSON, valid JSON with an invalid shape, hallucinated skill ids,
   circuit open.
