defmodule LevelupWeb.PathComponents do
  @moduledoc """
  Function components for gaps, paths, progress and the advisor.

  They only render what they are given; data comes from the LiveViews.
  """

  use Phoenix.Component

  import LevelupWeb.CoreComponents, only: [icon: 1]

  alias Levelup.LLM.Models
  alias Levelup.Planning.{Progress, Step}
  alias Levelup.Skills
  alias Levelup.Skills.Level

  @doc "Skill name for an id."
  def skill(id), do: Skills.skill_name(id)

  @doc "Lower-case level label."
  def level(level), do: level |> Level.label() |> String.downcase()

  ## Loading placeholders

  attr :class, :any, default: nil

  @doc "A grey placeholder block that pulses (unless reduced motion is on)."
  def skeleton(assigns) do
    ~H"""
    <div class={["rounded bg-slate-soft motion-safe:animate-pulse", @class]} aria-hidden="true"></div>
    """
  end

  @doc "Placeholder for the profile page while the live connection starts."
  def profile_skeleton(assigns) do
    ~H"""
    <div
      id="profile-skeleton"
      class="grid gap-8 lg:grid-cols-[300px_minmax(0,1fr)]"
      aria-busy="true"
      data-skeleton
    >
      <p class="sr-only">Loading your path…</p>
      <aside class="space-y-6">
        <.skeleton class="h-7 w-3/4" />
        <.skeleton class="h-4 w-1/2" />
        <.skeleton class="h-10 w-1/3" />
        <.skeleton class="h-2 w-full" />
        <.skeleton class="h-32 w-full rounded-xl" />
        <.skeleton class="h-48 w-full rounded-xl" />
      </aside>
      <div class="space-y-10">
        <section class="space-y-3">
          <.skeleton class="h-7 w-48" />
          <div class="grid gap-x-8 rounded-xl border border-rule bg-white p-5 lg:grid-cols-2">
            <div :for={_ <- 1..6} class="space-y-2 border-b border-rule py-3 last:border-0">
              <.skeleton class="h-4 w-32" />
              <.skeleton class="h-3 w-56" />
            </div>
          </div>
        </section>
        <section class="space-y-3">
          <.skeleton class="h-7 w-36" />
          <.step_skeleton :for={_ <- 1..3} />
        </section>
      </div>
    </div>
    """
  end

  @doc "Placeholder for one path step card."
  def step_skeleton(assigns) do
    ~H"""
    <div class="rounded-xl border border-rule bg-white p-5" aria-hidden="true">
      <div class="flex items-start justify-between gap-3">
        <div class="flex gap-3">
          <.skeleton class="h-7 w-7 rounded-full" />
          <div class="space-y-2">
            <.skeleton class="h-5 w-40" />
            <.skeleton class="h-3 w-56" />
          </div>
        </div>
        <.skeleton class="h-3 w-32" />
      </div>
      <div class="mt-4 space-y-2 sm:pl-10">
        <.skeleton class="h-3 w-full" />
        <.skeleton class="h-3 w-5/6" />
      </div>
    </div>
    """
  end

  @doc "Placeholder text lines, for an answer that is on its way."
  attr :lines, :integer, default: 3
  attr :on_tint, :boolean, default: false, doc: "lighter bars for tinted backgrounds"

  def text_skeleton(assigns) do
    ~H"""
    <div class="space-y-2" aria-hidden="true">
      <.skeleton
        :for={i <- 1..@lines}
        class={["h-3", if(i == @lines, do: "w-2/3", else: "w-full"), @on_tint && "bg-white/70"]}
      />
    </div>
    """
  end

  attr :class, :string, default: "h-4 w-4"

  @doc "A small spinning indicator for buttons."
  def spinner(assigns) do
    ~H"""
    <svg
      class={["motion-safe:animate-spin", @class]}
      viewBox="0 0 24 24"
      fill="none"
      aria-hidden="true"
    >
      <circle cx="12" cy="12" r="9" stroke="currentColor" stroke-opacity="0.25" stroke-width="3" />
      <path d="M21 12a9 9 0 0 0-9-9" stroke="currentColor" stroke-width="3" stroke-linecap="round" />
    </svg>
    """
  end

  ## Session ticks: the signature element. One mark per session.

  attr :step, Step, required: true
  attr :max, :integer, default: 40

  def session_ticks(assigns) do
    assigns =
      assign(assigns,
        shown: min(assigns.step.sessions, assigns.max),
        extra: max(assigns.step.sessions - assigns.max, 0)
      )

    ~H"""
    <div
      class="flex flex-wrap items-center gap-1"
      role="img"
      aria-label={"#{@step.sessions_done} of #{@step.sessions} sessions done"}
    >
      <span
        :for={i <- 1..@shown//1}
        class={[
          "h-3 w-1.5 rounded-sm",
          tick_class(@step, i)
        ]}
      >
      </span>
      <span :if={@extra > 0} class="ml-1 text-xs text-slate">+{@extra}</span>
    </div>
    """
  end

  defp tick_class(%Step{status: :skipped}, _i), do: "bg-rule"
  defp tick_class(%Step{sessions_done: done}, i) when i <= done, do: "bg-moss"

  defp tick_class(%Step{status: :in_progress, sessions_done: done}, i) when i == done + 1,
    do: "bg-marker"

  defp tick_class(_step, _i), do: "border border-slate/40"

  ## Progress

  attr :progress, Progress, required: true

  def progress_meter(assigns) do
    ~H"""
    <div>
      <div class="flex items-baseline justify-between">
        <p class="font-display text-4xl font-bold">{@progress.percent}%</p>
        <p class="text-sm text-slate">
          {@progress.done_steps} of {@progress.total_steps} steps
        </p>
      </div>
      <div class="mt-2 h-2 overflow-hidden rounded-full bg-slate-soft">
        <div class="h-full rounded-full bg-moss" style={"width: #{@progress.percent}%"}></div>
      </div>
      <p :if={@progress.finish_on} class="mt-3 text-sm">
        {@progress.sessions_left} sessions left. At one a day you finish on <strong>{Calendar.strftime(@progress.finish_on, "%-d %B")}</strong>.
      </p>
      <p
        :if={!@progress.finish_on and @progress.total_steps > 0}
        class="mt-3 text-sm font-semibold text-moss"
      >
        Path complete.
      </p>
      <p :if={idle?(@progress)} class="mt-2 rounded-md bg-marker-soft px-3 py-2 text-sm">
        Last session {@progress.days_idle} days ago. Nothing to redo: the finish date
        moved with you.
      </p>
    </div>
    """
  end

  defp idle?(%Progress{days_idle: days, sessions_left: left}),
    do: is_integer(days) and days > 1 and left > 0

  ## Gap

  attr :item, :map, required: true
  attr :removable, :boolean, default: true

  def gap_item(assigns) do
    ~H"""
    <li
      id={"gap-#{@item.skill_id}"}
      class="flex items-start justify-between gap-3 border-b border-rule py-3"
    >
      <div>
        <p class="font-semibold">{skill(@item.skill_id)}</p>
        <p class="text-sm text-slate">{gap_reason(@item)}</p>
        <p :if={@item.transfer_from} class="mt-1 text-sm text-moss">
          Shorter: you know {skill(@item.transfer_from)}.
        </p>
      </div>
      <button
        :if={@removable}
        type="button"
        phx-click="gap_remove"
        phx-disable-with="Removing…"
        phx-value-skill={@item.skill_id}
        class="shrink-0 rounded-md px-2 py-1 text-sm text-slate hover:bg-slate-soft hover:text-ink"
        aria-label={"Remove #{skill(@item.skill_id)} from the gap"}
      >
        Remove
      </button>
    </li>
    """
  end

  defp gap_reason(%{reason: :missing, target_level: target}),
    do: "Your goal needs it at #{level(target)} level."

  defp gap_reason(%{reason: :prerequisite, required_by: [one]}),
    do: "Comes first: #{skill(one)} builds on it."

  defp gap_reason(%{reason: :prerequisite, required_by: many}),
    do: "Comes first: #{Enum.map_join(many, ", ", &skill/1)} build on it."

  defp gap_reason(%{reason: :level_up, current_level: current, target_level: target}),
    do: "Level up from #{level(current)} to #{level(target)}."

  defp gap_reason(%{reason: :added}), do: "You added this."

  ## Path

  attr :step, Step, required: true
  attr :index, :integer, required: true
  attr :next?, :boolean, default: false
  attr :skip_hint, :string, default: nil

  def path_step(assigns) do
    ~H"""
    <li
      id={"step-#{@step.id}"}
      class={[
        "relative scroll-mt-6 rounded-xl border bg-white",
        Step.open?(@step) && "p-4 sm:p-5",
        !Step.open?(@step) && "px-4 py-3",
        @next? && "border-marker ring-2 ring-marker/40",
        !@next? && "border-rule",
        @step.status in [:done, :skipped] && "opacity-70"
      ]}
    >
      <div class="flex flex-wrap items-start justify-between gap-3">
        <div class="flex items-start gap-3">
          <span class={[
            "mt-0.5 flex h-7 w-7 shrink-0 items-center justify-center rounded-full text-sm font-semibold",
            status_dot(@step.status)
          ]}>
            <.icon :if={@step.status == :done} name="hero-check-mini" class="h-4 w-4" />
            <span :if={@step.status != :done}>{@index}</span>
          </span>
          <div>
            <h3 class="font-display text-lg font-bold leading-tight">
              {skill(@step.skill_id)}
              <span
                :if={@next?}
                class="ml-1 rounded bg-marker px-1.5 py-0.5 align-middle font-sans text-xs font-semibold"
              >
                Next up
              </span>
            </h3>
            <p class="text-sm text-slate">
              {step_kind(@step)}, about {hours(@step.estimate_minutes)}, {status_label(@step.status)}
            </p>
          </div>
        </div>
        <.session_ticks step={@step} />
      </div>

      <div
        :if={@step.focus && Step.open?(@step)}
        class="mt-3 space-y-1 text-sm leading-relaxed sm:pl-10"
      >
        <p>{@step.focus}</p>
        <p :if={@step.exercise}><span class="font-semibold">Try:</span> {@step.exercise}</p>
        <p :if={@step.content_source == :advisor} class="text-xs text-moss">Written by the advisor</p>
        <p :if={@skip_hint} class="rounded-md bg-moss-soft px-3 py-2 text-sm">{@skip_hint}</p>
      </div>

      <div class={["flex flex-wrap gap-2 sm:pl-10", if(Step.open?(@step), do: "mt-4", else: "mt-2")]}>
        <%= if Step.open?(@step) do %>
          <button
            type="button"
            phx-click="log_session"
            phx-disable-with="Logging…"
            phx-value-step={@step.id}
            class={action_class(:primary)}
          >
            Log a session
          </button>
          <button
            type="button"
            phx-click="complete"
            phx-disable-with="Saving…"
            phx-value-step={@step.id}
            class={action_class(:quiet)}
          >
            Mark done
          </button>
          <button
            type="button"
            phx-click="skip"
            phx-disable-with="Skipping…"
            phx-value-step={@step.id}
            class={action_class(:quiet)}
          >
            Skip
          </button>
        <% else %>
          <button
            type="button"
            phx-click="reopen"
            phx-disable-with="Reopening…"
            phx-value-step={@step.id}
            class={action_class(:quiet)}
          >
            Reopen
          </button>
        <% end %>
      </div>
    </li>
    """
  end

  defp status_dot(:done), do: "bg-moss text-white"
  defp status_dot(:in_progress), do: "bg-marker text-ink"
  defp status_dot(:skipped), do: "bg-rule text-slate"
  defp status_dot(:pending), do: "border border-slate/50 text-slate"

  defp step_kind(%Step{kind: :level_up}), do: "Level up"
  defp step_kind(%Step{reason: :prerequisite}), do: "Foundation"
  defp step_kind(%Step{}), do: "Learn"

  defp status_label(:pending), do: "not started"
  defp status_label(:in_progress), do: "in progress"
  defp status_label(:done), do: "done"
  defp status_label(:skipped), do: "skipped"

  @doc "Minutes as a short duration."
  def hours(minutes) when minutes < 60, do: "#{minutes} min"
  def hours(minutes) when rem(minutes, 60) == 0, do: "#{div(minutes, 60)} h"
  def hours(minutes), do: "#{Float.round(minutes / 60, 1)} h"

  @doc "Classes for the two button styles used on the path."
  def action_class(:primary),
    do:
      "rounded-md bg-ink px-3 py-1.5 text-sm font-semibold text-white hover:bg-ink/85 " <>
        "focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-marker " <>
        "phx-click-loading:cursor-wait phx-click-loading:opacity-70 phx-submit-loading:opacity-70"

  def action_class(:quiet),
    do:
      "rounded-md border border-rule px-3 py-1.5 text-sm font-semibold hover:bg-slate-soft " <>
        "focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-marker " <>
        "phx-click-loading:cursor-wait phx-click-loading:opacity-70 phx-submit-loading:opacity-70"

  ## Revisions

  attr :revision, :map, required: true

  def revision_item(assigns) do
    ~H"""
    <li class="py-3">
      <p class="text-sm">
        <span class="font-semibold">Change {@revision.number}:</span> {@revision.reason}
        <span class="text-slate">
          ({Calendar.strftime(@revision.inserted_at, "%-d %b, %H:%M")})
        </span>
      </p>
      <p class="mt-1 text-sm text-slate">{describe_diff(@revision)}</p>
    </li>
    """
  end

  @doc "A diff as one sentence."
  def describe_diff(%{added: added, removed: removed, moved: moved}) do
    [
      added != [] && "added #{names(added)}",
      removed != [] && "removed #{names(removed)}",
      moved != [] && "moved #{names(moved)}"
    ]
    |> Enum.filter(& &1)
    |> case do
      [] -> "No changes."
      parts -> parts |> Enum.join("; ") |> upcase_first() |> Kernel.<>(".")
    end
  end

  defp names(ids), do: Enum.map_join(ids, ", ", &skill/1)

  @doc ~S"""
  Upper-cases the first letter only. `String.capitalize/1` would lowercase the
  rest, turning "SQL" or "API" into "Sql" or "Api".

      iex> LevelupWeb.PathComponents.upcase_first("the API key was rejected")
      "The API key was rejected"
  """
  def upcase_first(<<first::utf8, rest::binary>>), do: String.upcase(<<first::utf8>>) <> rest
  def upcase_first(""), do: ""

  ## Advisor status

  attr :status, :map, required: true

  def advisor_status(assigns) do
    ~H"""
    <div class="flex items-center gap-2 text-sm" id="advisor-status">
      <span class={["h-2.5 w-2.5 shrink-0 rounded-full", status_color(@status)]}></span>
      <span>{status_text(@status)}</span>
    </div>
    """
  end

  defp status_color(%{fault: fault}) when not is_nil(fault), do: "bg-alert"
  defp status_color(%{breaker: :open}), do: "bg-alert"
  defp status_color(%{breaker: :half_open}), do: "bg-marker"
  defp status_color(%{configured?: false}), do: "bg-slate"
  defp status_color(_status), do: "bg-moss"

  defp status_text(%{fault: fault}) when not is_nil(fault),
    do: "Simulated outage: #{fault_label(fault)}"

  defp status_text(%{breaker: :open}), do: "Advisor paused after repeated failures"
  defp status_text(%{breaker: :half_open}), do: "Advisor reconnecting"

  defp status_text(%{configured?: false, model: model}),
    do:
      "Advisor offline: set #{Models.provider_env(model.provider)} to use #{model.label}. Using built-in rules."

  defp status_text(%{model: model}),
    do: "Advisor online: #{model.label}, via #{Models.provider_label(model.provider)}"

  @doc """
  What to check when the provider rejected the API key on the last call, or nil.
  """
  def key_hint(%{fault: nil, model: model, recent: [%{result: {:http, status}} | _]})
      when status in [401, 403] do
    "#{Models.provider_label(model.provider)} rejected the API key. Check " <>
      "#{Models.provider_env(model.provider)}: it must be an API key from " <>
      "#{Models.provider_label(model.provider)}, from an account with API credit. Then restart the app." <>
      fingerprint_note(model.provider)
  end

  def key_hint(_status), do: nil

  defp fingerprint_note(provider) do
    case Levelup.LLM.key_fingerprint(provider) do
      nil ->
        ""

      fingerprint ->
        " The app is using the key #{fingerprint}; compare it with the key in the " <>
          "#{Models.provider_label(provider)} console. A variable set in your terminal " <>
          "overrides .env."
    end
  end

  @doc """
  A suggestion to switch models when the current one keeps failing, or nil.
  During a simulated outage switching wouldn't help, so there is none.
  """
  def switch_hint(%{fault: fault}) when not is_nil(fault), do: nil

  def switch_hint(%{model: model, models: models} = status) do
    others = for %{model: other, available?: true} <- models, other.id != model.id, do: other

    cond do
      not struggling?(status) ->
        nil

      others != [] ->
        "#{model.label} keeps failing. Try another model, for example #{hd(others).label}."

      true ->
        "#{model.label} keeps failing. Add a key for another provider to switch models."
    end
  end

  defp struggling?(%{breaker: breaker, failures: failures}),
    do: breaker != :closed or failures >= 2

  @doc "Label for a simulated fault."
  def fault_label(:timeout), do: "model times out"
  def fault_label(:server_error), do: "model returns HTTP 503"
  def fault_label(:malformed_output), do: "model answers prose, not JSON"
end
