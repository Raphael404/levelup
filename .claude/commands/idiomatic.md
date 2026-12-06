---
description: Review a file for idiomatic Elixir/Phoenix and fix what's off
argument-hint: <path to .ex/.exs/.heex file>
---

Make `$ARGUMENTS` idiomatic Elixir.

1. Load the `elixir-idioms` skill (and `liveview-patterns` for LiveView files).
2. List concrete issues first, each with the line and the idiom it breaks
   (e.g. "nested `if` on struct field → multi-clause function with pattern
   match"). Flag habits carried over from TypeScript/JavaScript explicitly.
3. Fix them without changing behaviour. Keep public function names and specs.
4. Run `mix format`, `mix credo --strict <file>` and the related tests.
5. Summarise what changed in two or three lines, explaining any idiom I might
   not know yet.
