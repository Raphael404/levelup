# 007 · LLM gateway

- **Status:** done
- **Branch:** `feat/llm-gateway`
- **Capability:** agent feature (infrastructure)
- **Decisions:** D9, D10

## Goal

One safe way to call an LLM: timeout, retry, circuit breaker, fault injection,
telemetry, and a provider behaviour so tests never hit the network.

## Steps

- [x] `Levelup.LLM` behaviour; `Levelup.LLM.Anthropic` with Req
- [x] `Levelup.LLM.Gateway` GenServer: breaker + fault mode; calls run in Task.Supervisor
- [x] retry with backoff for transient errors only
- [x] telemetry events `[:levelup, :llm, :call]`
- [x] Mox tests for every failure mode
