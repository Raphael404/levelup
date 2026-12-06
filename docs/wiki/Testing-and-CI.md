# Testing and CI

## Locally

```bash
mix test            # all tests, no network (the LLM is a Mox mock)
mix test --cover    # with coverage (threshold 85%)
mix precommit       # warnings as errors, format check, credo --strict, tests
```

| Suite | Path | Covers |
|---|---|---|
| Unit | `test/levelup/` | graph, goals, profiles, gap rules, ordering, replanning, LLM gateway and provider, advisor and fallbacks |
| Integration | `test/levelup_web/` | LiveView flows, components, Markdown export |

Failure modes tested for the LLM: timeout, HTTP 500/503/529, 429 then success,
crash, malformed JSON, wrong shape, invented skill ids, circuit open, no key.
Both providers are tested against stubbed HTTP (`Req.Test`), including an
OpenAI-compatible server without a key, and model switching is tested in the
gateway and in the UI.

## CI (`.github/workflows/ci.yml`)

| Job | Runs on | Does |
|---|---|---|
| Lint | Ubuntu | format check, compile with warnings as errors, credo strict |
| Tests | Ubuntu, macOS, Windows | unit and integration suites; coverage on Ubuntu |
| Assets | Ubuntu | production asset build and digest |
| Docker | Ubuntu | builds the image, starts it, checks home, profile and export pages |

Deps and builds are cached; a newer push cancels an older run.

## Wiki (`.github/workflows/wiki.yml`)

Pages in `docs/wiki/` are published to this wiki on every push to `main`.
