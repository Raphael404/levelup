---
name: elixir-idioms
description: Idiomatic Elixir rules with before/after examples. Use before writing or reviewing any .ex/.exs file in this repo, especially when translating a habit from TypeScript or JavaScript.
---

# Elixir idioms for this repo

The judges score how idiomatic the code is. When a JS/TS habit shows up, replace
it with the Elixir way below.

## 1. Pattern matching instead of conditionals

```elixir
# ✗ TS habit
def label(step) do
  if step.status == :done, do: "Done", else: if(step.status == :skipped, do: "Skipped", else: "To do")
end

# ✓ multi-clause function
def label(%Step{status: :done}), do: "Done"
def label(%Step{status: :skipped}), do: "Skipped"
def label(%Step{}), do: "To do"
```

## 2. Tagged tuples and `with`, not exceptions

```elixir
# ✗ try/catch flow
try do
  body = fetch!(prompt)
  json = Jason.decode!(body)
  validate!(json)
rescue
  e -> {:error, e}
end

# ✓ happy path in `with`, errors fall through as data
with {:ok, body} <- fetch(prompt),
     {:ok, json} <- Jason.decode(body),
     {:ok, review} <- Review.validate(json) do
  {:ok, review}
end
```

Bang functions (`get!/1`) exist only where a missing value is a bug.

## 3. Data transformation with pipes and Enum

```elixir
# ✗ mutable accumulator thinking
result = []
for s <- skills do
  if s.level >= 3, do: result = [s.name | result]   # doesn't even work in Elixir
end

# ✓
skills
|> Enum.filter(&(&1.level >= 3))
|> Enum.map(& &1.name)
```

Use `Enum.reduce/3` for accumulation, `Map.new/2` to build maps, `MapSet` for
membership, `Enum.group_by/3` for grouping.

## 4. Structs for domain data

```elixir
defmodule Levelup.Planning.GapItem do
  @moduledoc "One skill the user still needs for their goal."
  @enforce_keys [:skill_id, :reason]
  defstruct [:skill_id, :reason, :transfer_from, required_by: []]

  @type reason :: :missing | :level_up | :prerequisite | :added_by_user
  @type t :: %__MODULE__{skill_id: pos_integer(), reason: reason()}
end
```

## 5. Validation belongs to changesets

```elixir
def changeset(profile_skill, attrs) do
  profile_skill
  |> cast(attrs, [:skill_id, :level, :years])
  |> validate_required([:skill_id, :level])
  |> validate_number(:years, greater_than_or_equal_to: 0, less_than: 60)
  |> unique_constraint([:profile_id, :skill_id])
end
```

Validate external JSON (LLM output) with **embedded schemas** the same way.

## 6. Processes only for runtime state

- Read-only data loaded once → `:persistent_term`.
- Shared mutable state across requests → `GenServer`/`Agent` under the supervisor.
- One-off concurrent or risky work → `Task.Supervisor.async_nolink/2` + `Task.yield/2`.
- Never a GenServer just to "organise code". Modules do that.

## 7. Docs and specs

Every public module has `@moduledoc`; every public function has `@doc` and
`@spec`. Private helpers (`defp`) need neither.

## 8. Naming

`snake_case` functions and variables, `CamelCase` modules, `?` for booleans,
`!` for raising variants, no `get_`/`is_` prefixes (`active?/1`, not `is_active/1`).

## Checklist before committing

- [ ] no `if` chain that could be a function head or `case`
- [ ] no `try/rescue` used for flow control
- [ ] errors are `{:error, reason}` with a meaningful atom or changeset
- [ ] no `Repo` calls outside `lib/levelup/`
- [ ] `mix format` and `mix credo --strict` are clean
