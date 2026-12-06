# Agent feature and LLM resilience

## What the model does

| Feature | Model output | Guardrail |
|---|---|---|
| Path review | focus, exercise and skip hints per step | notes for skills not on the path are dropped |
| Question the order | an answer, maybe a new order | offered only if it has exactly the path's steps and breaks no prerequisite |
| Goal in your own words | skill ids with levels | ids outside the graph are dropped, at most 8 |

Every prompt asks for one JSON object in a stated shape.
`Levelup.Advisor.Output` extracts it, decodes it and casts it with an embedded
Ecto schema. Functions return `{:ok, result}` or `{:fallback, result, reason}`.

## When the model fails

`Levelup.LLM.Gateway` handles every call:

1. **Circuit breaker:** after 3 failures in a row calls fail fast for 30 s, then one probe is let through.
2. **Timeout:** each call runs in a `Task.Supervisor` child and is killed after the timeout.
3. **Retry:** timeouts, 429, 5xx and network errors are retried with backoff.
4. **Fallback:** the advisor answers from the graph and the UI says why.

A missing API key isn't a failure: the advisor simply uses its rules.

## Trying failures

The **Simulate an LLM outage** switch injects a timeout, an HTTP 503 or a prose
answer through the same code path as a real failure. The side rail shows recent
calls with attempts and duration.
