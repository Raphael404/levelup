# 002 · Phoenix scaffold

- **Status:** todo
- **Branch:** `chore/phoenix-scaffold`
- **Capability:** tooling
- **Decisions:** D1, D3

## Goal

A running Phoenix LiveView app with SQLite, linting and a one-command check.

## Approach

`mix phx.new levelup --database sqlite3 --no-gettext --no-mailer --no-dashboard`.
Drop `dns_cluster` (single node). Add `credo`, `mox`, `req`. Add a `precommit` alias:
`compile --warnings-as-errors`, `format --check-formatted`, `credo --strict`, `test`.

## Steps

- [ ] generate app, remove unused pieces
- [ ] add deps: req, credo, mox
- [ ] `mix precommit` alias, `.credo.exs`
- [ ] generated tests pass
