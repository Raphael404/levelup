---
name: liveview-patterns
description: Phoenix LiveView 1.0 patterns used in this repo (async work, streams, forms, components). Use before writing or changing anything in lib/levelup_web/.
---

# LiveView patterns

## Mount small, load the rest

```elixir
def mount(%{"id" => id}, _session, socket) do
  profile = Profiles.get_profile!(id)

  {:ok,
   socket
   |> assign(:profile, profile)
   |> assign_async(:review, fn -> {:ok, %{review: Advisor.review(profile)}} end)}
end
```

In the template, render `@review` with `<.async_result :let={review} assign={@review}>`,
which handles `:loading` and `:failed` states for you.

## Long-running work triggered by an event: `start_async/3`

```elixir
def handle_event("ask", %{"question" => q}, socket) do
  {:noreply, start_async(socket, :answer, fn -> Advisor.challenge(socket.assigns.path, q) end)}
end

def handle_async(:answer, {:ok, {:ok, answer}}, socket), do: ...
def handle_async(:answer, {:ok, {:fallback, answer, reason}}, socket), do: ...
def handle_async(:answer, {:exit, reason}, socket), do: ...   # task crashed
```

Never block `handle_event/3` on a network call.

## Forms

- Build forms with `to_form(changeset)` and `<.simple_form for={@form}>`.
- `phx-change="validate"` re-runs the changeset with `action: :validate`.
- Inputs for has_many children: `<.inputs_for>`.

## Lists that change: streams

Use `stream/3` and `stream_insert/3` for lists the user edits, so LiveView only
patches the changed rows.

## Components

- Function components (`attr`, `slot`, `~H`) in `LevelupWeb.*Components`.
- A component renders; it doesn't fetch data or call contexts.

## Events

`handle_event/3` should be three lines: call the context, assign the result,
put a flash. Business rules live in `Levelup.*`.

## Tests

```elixir
{:ok, view, _html} = live(conn, ~p"/profiles/#{profile}")
view |> element("#step-#{step.id} button", "Done") |> render_click()
assert has_element?(view, "#next-step", "Node.js")
```
