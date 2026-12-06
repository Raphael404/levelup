defmodule LevelupWeb.ProfileLive.Show do
  @moduledoc """
  The profile page: gap, path, progress and the advisor, in that order.

  Slow work (every LLM call) runs in `start_async/3`, so the page stays
  responsive and a failed call only changes what the advisor panel shows.
  The page subscribes to path changes and to the LLM gateway status, so
  other tabs and the outage switch update it live.

  Data loads once the live connection is up; the first HTTP render shows
  skeleton cards instead, so the database isn't queried twice per visit.
  """

  use LevelupWeb, :live_view

  import LevelupWeb.PathComponents

  alias Levelup.{Advisor, LLM, Planning, Profiles, Skills}
  alias Levelup.Advisor.{Answer, Review}
  alias Levelup.LLM.{Gateway, Models}
  alias Levelup.Planning.Step
  alias Levelup.Profiles.Profile

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    profile = Profiles.get_profile!(id)

    socket =
      assign(socket,
        page_title: profile.name,
        profile: profile,
        review: nil,
        review_reason: nil,
        reviewing?: false,
        review_scope: :next,
        chat: [],
        ask_form: empty_ask_form(),
        interpreting?: false
      )

    if connected?(socket) do
      Planning.subscribe(profile)
      Gateway.subscribe()

      {:ok,
       socket
       |> assign(loading?: false, llm: Advisor.status())
       |> load(profile)
       |> maybe_interpret_goal()}
    else
      {:ok, assign(socket, loading?: true)}
    end
  end

  defp open_count(steps), do: Enum.count(steps, &Step.open?/1)

  defp empty_ask_form, do: to_form(%{"question" => ""})

  ## Loading

  defp load(socket, %Profile{} = profile) do
    goal = goal_or_nil(profile)
    steps = if goal, do: ensure_steps(profile), else: []

    socket
    |> assign(
      page_title: profile.name,
      profile: profile,
      goal: goal,
      gap: gap_or_nil(profile),
      steps: steps,
      next_step: Planning.next_step(steps),
      progress: Planning.progress(steps, profile.daily_minutes),
      revisions: Planning.list_revisions(profile)
    )
    |> assign_add_options()
  end

  defp goal_or_nil(profile) do
    case Profiles.goal(profile) do
      {:ok, goal} -> goal
      :error -> nil
    end
  end

  defp gap_or_nil(profile) do
    case Planning.gap(profile) do
      {:ok, gap} -> gap
      {:error, :no_goal} -> nil
    end
  end

  defp ensure_steps(profile) do
    case Planning.ensure_path(profile) do
      {:ok, steps} -> steps
      {:error, _reason} -> []
    end
  end

  defp reload(socket), do: load(socket, Profiles.get_profile!(socket.assigns.profile.id))

  defp assign_add_options(socket) do
    taken =
      MapSet.new(
        Map.keys(Profiles.known_levels(socket.assigns.profile)) ++
          if(socket.assigns.gap, do: Enum.map(socket.assigns.gap.items, & &1.skill_id), else: [])
      )

    options =
      for skill <- Skills.list_skills(),
          not MapSet.member?(taken, skill.id),
          do: {skill.name, skill.id}

    assign(socket, add_options: options)
  end

  # A free-text goal that hasn't been mapped to skills yet.
  defp maybe_interpret_goal(
         %{assigns: %{profile: %Profile{goal_kind: :custom, custom_targets: []} = profile}} =
           socket
       ) do
    if connected?(socket) do
      socket
      |> assign(interpreting?: true)
      |> start_async(:interpret, fn -> Advisor.interpret_goal(profile.goal_text) end)
    else
      socket
    end
  end

  defp maybe_interpret_goal(socket), do: socket

  ## Events: progress

  @impl true
  def handle_event(action, %{"step" => id}, socket)
      when action in ~w(log_session complete skip reopen) do
    profile = socket.assigns.profile
    step = Planning.get_step!(profile, String.to_integer(id))

    {:ok, step} = step_action(action, profile, step)
    socket = reload(socket)
    {:noreply, put_flash(socket, :info, step_feedback(action, step, socket.assigns.next_step))}
  end

  ## Events: gap

  def handle_event("gap_remove", %{"skill" => id}, socket),
    do: adjust_gap(socket, String.to_integer(id), :remove, "Removed")

  def handle_event("gap_add", %{"skill_id" => id}, socket) when id != "",
    do: adjust_gap(socket, String.to_integer(id), :add, "Added")

  def handle_event("gap_add", _params, socket), do: {:noreply, socket}

  def handle_event("gap_restore", %{"skill" => id}, socket) do
    skill_id = String.to_integer(id)
    {:ok, profile} = Profiles.reset_gap_adjustment(socket.assigns.profile, skill_id)
    replanned(socket, profile, "Put back #{Skills.skill_name(skill_id)}")
  end

  ## Events: advisor

  def handle_event("review", _params, %{assigns: %{reviewing?: true}} = socket),
    do: {:noreply, socket}

  def handle_event("review", params, socket) do
    profile = socket.assigns.profile
    scope = if params["scope"] == "all", do: :all, else: :next

    {:noreply,
     socket
     |> assign(reviewing?: true, review_scope: scope)
     |> start_async(:review, fn -> Advisor.review(profile, scope) end)}
  end

  def handle_event("ask", %{"question" => question}, socket) do
    case String.trim(question) do
      "" ->
        {:noreply, socket}

      question ->
        profile = socket.assigns.profile

        entry = %{
          id: System.unique_integer([:positive]),
          question: question,
          answer: nil,
          reason: nil
        }

        {:noreply,
         socket
         |> update(:chat, &(&1 ++ [entry]))
         |> assign(ask_form: empty_ask_form())
         |> start_async({:challenge, entry.id}, fn -> Advisor.challenge(profile, question) end)}
    end
  end

  def handle_event("apply_order", %{"entry" => id}, socket) do
    entry = Enum.find(socket.assigns.chat, &(&1.id == String.to_integer(id)))

    with %{answer: %Answer{guard: :valid, proposed_order: order}} <- entry,
         {:ok, result} <- Advisor.apply_order(socket.assigns.profile, order) do
      {:noreply,
       socket |> put_flash(:info, "New order applied. " <> describe_diff(result.diff)) |> reload()}
    else
      _ -> {:noreply, put_flash(socket, :error, "That order can't be applied any more.")}
    end
  end

  def handle_event("set_fault", %{"fault" => value}, socket) do
    :ok = Gateway.set_fault(Enum.find(Gateway.faults(), &(Atom.to_string(&1) == value)))
    {:noreply, socket}
  end

  def handle_event("select_model", %{"model" => id}, socket) do
    case Advisor.select_model(id) do
      :ok -> {:noreply, socket}
      {:error, _reason} -> {:noreply, put_flash(socket, :error, "That model isn't available.")}
    end
  end

  def handle_event("reset_llm", _params, socket) do
    :ok = Gateway.reset()
    {:noreply, socket}
  end

  defp step_feedback("log_session", %{status: :done} = step, next),
    do: "#{Skills.skill_name(step.skill_id)} done." <> next_up(next)

  defp step_feedback("log_session", step, _next),
    do:
      "Session logged: #{Skills.skill_name(step.skill_id)}, #{step.sessions_done} of #{step.sessions}."

  defp step_feedback("complete", step, next),
    do: "#{Skills.skill_name(step.skill_id)} marked done." <> next_up(next)

  defp step_feedback("skip", step, next),
    do: "#{Skills.skill_name(step.skill_id)} skipped." <> next_up(next)

  defp step_feedback("reopen", step, _next),
    do: "#{Skills.skill_name(step.skill_id)} is back on your path."

  defp next_up(nil), do: " That was the last step."
  defp next_up(step), do: " Next up: #{Skills.skill_name(step.skill_id)}."

  defp step_action("log_session", profile, step), do: Planning.log_session(profile, step)
  defp step_action("complete", profile, step), do: Planning.complete_step(profile, step)
  defp step_action("skip", profile, step), do: Planning.skip_step(profile, step)
  defp step_action("reopen", profile, step), do: Planning.reopen_step(profile, step)

  defp adjust_gap(socket, skill_id, action, verb) do
    case Profiles.adjust_gap(socket.assigns.profile, skill_id, action) do
      {:ok, profile} ->
        replanned(socket, profile, "#{verb} #{Skills.skill_name(skill_id)}")

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "That skill can't be changed.")}
    end
  end

  defp replanned(socket, profile, reason) do
    case Planning.replan(profile, reason) do
      {:ok, %{diff: diff}} ->
        {:noreply,
         socket |> put_flash(:info, "Path updated. " <> describe_diff(diff)) |> load(profile)}

      {:error, _reason} ->
        {:noreply, load(socket, profile)}
    end
  end

  ## Async results

  @impl true
  def handle_async(:review, {:ok, {:ok, %Review{} = review}}, socket),
    do:
      {:noreply,
       socket |> assign(review: review, review_reason: nil, reviewing?: false) |> reload()}

  def handle_async(:review, {:ok, {:fallback, %Review{} = review, reason}}, socket),
    do: {:noreply, assign(socket, review: review, review_reason: reason, reviewing?: false)}

  def handle_async(:review, {:ok, {:error, :no_goal}}, socket),
    do: {:noreply, socket |> assign(reviewing?: false) |> put_flash(:error, "Pick a goal first.")}

  def handle_async(:review, {:exit, reason}, socket),
    do: {:noreply, assign(socket, review_reason: {:crashed, reason}, reviewing?: false)}

  def handle_async({:challenge, id}, {:ok, result}, socket) do
    {answer, reason} =
      case result do
        {:ok, answer} ->
          {answer, nil}

        {:fallback, answer, reason} ->
          {answer, reason}

        {:error, :no_goal} ->
          {%Answer{text: "Pick a goal first.", guard: :none, source: :engine}, nil}
      end

    {:noreply, update_entry(socket, id, answer: answer, reason: reason)}
  end

  def handle_async({:challenge, id}, {:exit, reason}, socket) do
    answer = %Answer{text: "The question couldn't be answered.", guard: :none, source: :engine}
    {:noreply, update_entry(socket, id, answer: answer, reason: {:crashed, reason})}
  end

  def handle_async(:interpret, {:ok, result}, socket) do
    profile = socket.assigns.profile

    with {status, targets, _reason} when status in [:ok, :fallback] <-
           normalize_interpret(result),
         {:ok, profile} <- Profiles.set_custom_goal(profile, profile.goal_text, targets),
         {:ok, _result} <- Planning.replan(profile, "Mapped your goal to skills") do
      {:noreply,
       socket
       |> assign(interpreting?: false)
       |> put_flash(:info, interpret_message(status))
       |> load(profile)}
    else
      _ ->
        {:noreply,
         socket
         |> assign(interpreting?: false)
         |> put_flash(
           :error,
           "No skills match that goal. Try naming a technology, or pick a role."
         )}
    end
  end

  def handle_async(:interpret, {:exit, _reason}, socket),
    do:
      {:noreply,
       socket
       |> assign(interpreting?: false)
       |> put_flash(:error, "Your goal couldn't be mapped.")}

  defp normalize_interpret({:ok, targets}), do: {:ok, targets, nil}
  defp normalize_interpret(other), do: other

  defp interpret_message(:ok), do: "The advisor mapped your goal to skills."

  defp interpret_message(:fallback),
    do: "The advisor wasn't available, so your goal was matched by skill names."

  defp update_entry(socket, id, attrs) do
    update(socket, :chat, fn chat ->
      Enum.map(chat, fn
        %{id: ^id} = entry -> Map.merge(entry, Map.new(attrs))
        entry -> entry
      end)
    end)
  end

  ## PubSub

  @impl true
  def handle_info({:path_updated, _profile_id}, socket), do: {:noreply, reload(socket)}

  # The broadcast carries the gateway state; Advisor.status/0 adds which
  # models are configured, which only this side can check.
  def handle_info({:llm_status, _status}, socket),
    do: {:noreply, assign(socket, llm: Advisor.status())}

  ## Render

  @impl true
  def render(%{loading?: true} = assigns) do
    ~H"""
    <.profile_skeleton />
    """
  end

  def render(assigns) do
    ~H"""
    <div class="grid gap-8 lg:grid-cols-[300px_minmax(0,1fr)]">
      <aside class="space-y-6 self-start lg:sticky lg:top-6">
        <div>
          <h1 class="font-display text-2xl font-bold leading-tight">{@profile.name}</h1>
          <p :if={@goal} class="mt-1 text-slate">
            Goal: <span class="font-semibold text-ink">{@goal.name}</span>
          </p>
          <p :if={!@goal && !@interpreting?} class="mt-1 text-alert">No goal yet.</p>
          <p :if={@interpreting?} class="mt-1 text-slate" id="interpreting">
            Mapping "{@profile.goal_text}" to skills…
          </p>
          <div class="mt-3 flex gap-4 text-sm font-semibold">
            <.link navigate={~p"/profiles/#{@profile}/edit"} class="text-moss hover:underline">
              Edit profile
            </.link>
            <.link href={~p"/profiles/#{@profile}/export"} class="text-moss hover:underline">
              Export as Markdown
            </.link>
          </div>
        </div>

        <.progress_meter progress={@progress} />

        <div :if={@next_step} class="rounded-xl bg-marker-soft p-4" id="next-step">
          <p class="text-sm text-slate">Today, {@profile.daily_minutes} minutes on</p>
          <p class="font-display text-xl font-bold">{skill(@next_step.skill_id)}</p>
          <p class="text-sm">Session {@next_step.sessions_done + 1} of {@next_step.sessions}</p>
          <button
            type="button"
            phx-click="log_session"
            phx-disable-with="Logging…"
            phx-value-step={@next_step.id}
            class={["mt-3", action_class(:primary)]}
          >
            Log today's session
          </button>
        </div>

        <div class="space-y-3 rounded-xl border border-rule bg-white p-4">
          <h2 class="font-display text-lg font-bold">Advisor</h2>
          <.advisor_status status={@llm} />
          <form phx-change="select_model" id="model-form">
            <label for="model" class="block text-sm text-slate">Model</label>
            <select id="model" name="model" class="mt-1 w-full rounded-md border-rule text-sm">
              <optgroup
                :for={{provider, entries} <- Enum.group_by(@llm.models, & &1.model.provider)}
                label={Models.provider_label(provider)}
              >
                <option
                  :for={%{model: model, available?: available?} <- entries}
                  value={model.id}
                  selected={model.id == @llm.model.id}
                  disabled={!available?}
                >
                  {model.label}{if !available?, do: " (set #{Models.provider_env(provider)})"}
                </option>
              </optgroup>
            </select>
          </form>
          <p
            :if={key_hint = key_hint(@llm)}
            id="key-hint"
            class="rounded-md bg-alert-soft px-3 py-2 text-sm"
          >
            {key_hint}
          </p>
          <p
            :if={hint = switch_hint(@llm)}
            id="switch-hint"
            class="rounded-md bg-marker-soft px-3 py-2 text-sm"
          >
            {hint}
          </p>
          <form phx-change="set_fault" id="fault-form">
            <label for="fault" class="block text-sm text-slate">Simulate an LLM outage</label>
            <select id="fault" name="fault" class="mt-1 w-full rounded-md border-rule text-sm">
              <option value="" selected={is_nil(@llm.fault)}>Off</option>
              <option :for={fault <- Gateway.faults()} value={fault} selected={@llm.fault == fault}>
                {fault_label(fault)}
              </option>
            </select>
          </form>
          <div :if={@llm.recent != []}>
            <p class="text-sm text-slate">Recent calls</p>
            <ul class="mt-1 space-y-1 text-sm">
              <li :for={call <- Enum.take(@llm.recent, 4)} class="flex justify-between gap-2">
                <span class={if call.result == :ok, do: "text-moss", else: "text-alert"}>
                  {if call.result == :ok,
                    do: "Answered",
                    else: upcase_first(LLM.describe(call.result))}
                </span>
                <span class="shrink-0 text-slate">
                  {tries(call.attempts)}{if call.attempts > 0, do: ", #{call.ms} ms"}
                </span>
              </li>
            </ul>
          </div>
          <button
            :if={@llm.breaker != :closed}
            type="button"
            phx-click="reset_llm"
            phx-disable-with="Retrying…"
            class={action_class(:quiet)}
          >
            Retry the advisor now
          </button>
        </div>
      </aside>

      <div class="space-y-12">
        <nav
          aria-label="Sections"
          class="sticky top-0 z-10 -mx-2 -mb-6 flex gap-1 overflow-x-auto bg-paper/95 px-2 py-2 text-sm backdrop-blur"
        >
          <a
            :for={
              {id, label} <- [
                {"gap", "Skills you need"},
                {"path", "Your path"},
                {"ask", "Question the order"},
                {"history", "History"}
              ]
            }
            href={"##{id}"}
            class="whitespace-nowrap rounded-full px-3 py-1 font-semibold text-slate hover:bg-slate-soft hover:text-ink focus-visible:outline focus-visible:outline-2 focus-visible:outline-marker"
          >
            {label}
          </a>
        </nav>
        <section id="gap" aria-labelledby="gap-title" class="scroll-mt-14">
          <h2 id="gap-title" class="font-display text-2xl font-bold">Skills you need</h2>
          <%= if @gap do %>
            <p class="mt-1 text-slate">
              {length(@gap.items)} to learn for this goal.
              <span :if={@gap.covered != []}>
                You already cover {Enum.map_join(@gap.covered, ", ", &skill/1)}.
              </span>
            </p>
            <ul class="mt-4 grid gap-x-8 rounded-xl border border-rule bg-white px-5 pb-px lg:grid-cols-2">
              <.gap_item :for={item <- @gap.items} item={item} />
              <li :if={@gap.items == []} class="py-3 text-slate">
                Nothing left to learn for this goal.
              </li>
            </ul>
            <div :if={@gap.removed != []} class="mt-3 text-sm">
              <span class="text-slate">You removed:</span>
              <button
                :for={id <- @gap.removed}
                type="button"
                phx-click="gap_restore"
                phx-disable-with="Putting back…"
                phx-value-skill={id}
                class="ml-2 rounded-md border border-rule px-2 py-0.5 hover:bg-slate-soft"
              >
                Put back {skill(id)}
              </button>
            </div>
            <form phx-submit="gap_add" class="mt-4 flex flex-wrap items-end gap-2" id="gap-add-form">
              <label class="text-sm">
                <span class="block text-slate">Add a skill to learn</span>
                <select name="skill_id" class="mt-1 rounded-md border-rule text-sm">
                  <option value="">Pick a skill</option>
                  <option :for={{name, id} <- @add_options} value={id}>{name}</option>
                </select>
              </label>
              <button type="submit" class={action_class(:quiet)} phx-disable-with="Adding…">
                Add
              </button>
            </form>
          <% else %>
            <p class="mt-2 text-slate">Choose a goal to see which skills you're missing.</p>
          <% end %>
        </section>

        <section id="path" aria-labelledby="path-title" class="scroll-mt-14">
          <div class="flex flex-wrap items-end justify-between gap-3">
            <div>
              <h2 id="path-title" class="font-display text-2xl font-bold">Your path</h2>
              <p class="mt-1 text-slate">
                Each mark is one {@profile.daily_minutes}-minute session. Skills that others build on come first.
              </p>
            </div>
            <div :if={open_count(@steps) > 0} class="flex flex-wrap gap-2">
              <button
                type="button"
                phx-click="review"
                phx-value-scope="next"
                disabled={@reviewing?}
                aria-busy={to_string(@reviewing? and @review_scope == :next)}
                class={[
                  "inline-flex items-center gap-2 disabled:cursor-wait disabled:opacity-80",
                  action_class(:primary)
                ]}
                id="review-button"
              >
                <.spinner :if={@reviewing? and @review_scope == :next} />
                {if @reviewing? and @review_scope == :next,
                  do: "Reviewing…",
                  else: "Review next #{min(open_count(@steps), 4)} steps"}
              </button>
              <button
                :if={open_count(@steps) > 4}
                type="button"
                phx-click="review"
                phx-value-scope="all"
                disabled={@reviewing?}
                aria-busy={to_string(@reviewing? and @review_scope == :all)}
                title="Advice for every step. Takes longer."
                class={[
                  "inline-flex items-center gap-2 disabled:cursor-wait disabled:opacity-80",
                  "bg-white",
                  action_class(:quiet)
                ]}
                id="review-all-button"
              >
                <.spinner :if={@reviewing? and @review_scope == :all} />
                {if @reviewing? and @review_scope == :all,
                  do: "Reviewing…",
                  else: "Review whole path"}
              </button>
            </div>
          </div>

          <div
            :if={@reviewing?}
            id="review-pending"
            class="mt-4 space-y-3 rounded-xl border border-moss bg-moss-soft p-4"
          >
            <p class="text-sm font-semibold">
              {if @review_scope == :all,
                do: "The advisor is reading your whole path. This takes a little longer…",
                else: "The advisor is reading your next steps…"}
            </p>
            <.text_skeleton lines={3} on_tint />
          </div>

          <div
            :if={@review && !@reviewing?}
            id="review"
            class="mt-4 rounded-xl border border-moss bg-moss-soft p-4"
          >
            <p class="text-sm font-semibold">
              {if @review.source == :llm, do: "Advisor review", else: "Built-in review"}
            </p>
            <p class="mt-1">{@review.summary}</p>
            <p :if={@review_reason} class="mt-2 text-sm text-alert" id="review-fallback">
              The advisor couldn't help this time ({LLM.describe(@review_reason)}), so this comes from Levelup's own rules.
            </p>
          </div>

          <ol class="mt-6 space-y-3">
            <.path_step
              :for={{step, index} <- Enum.with_index(@steps, 1)}
              step={step}
              index={index}
              next?={@next_step && step.id == @next_step.id}
              skip_hint={skip_hint(@review, step.skill_id)}
            />
          </ol>
          <p :if={@steps == [] and @goal} class="mt-4 text-slate">
            No steps: you already have everything this goal needs.
          </p>
        </section>

        <section id="ask" aria-labelledby="ask-title" class="scroll-mt-14">
          <h2 id="ask-title" class="font-display text-2xl font-bold">Question the order</h2>
          <p class="mt-1 text-slate">
            Ask why one skill comes before another. The advisor can suggest a new order; Levelup only
            offers it if nothing is learned before what it builds on.
          </p>
          <ul class="mt-4 space-y-4">
            <li
              :for={entry <- @chat}
              id={"ask-#{entry.id}"}
              class="rounded-xl border border-rule bg-white p-4"
            >
              <p class="font-semibold">{entry.question}</p>
              <div :if={!entry.answer} class="mt-3" id={"ask-#{entry.id}-pending"}>
                <p class="sr-only">The advisor is answering…</p>
                <.text_skeleton lines={2} />
              </div>
              <div :if={entry.answer} class="mt-2 space-y-2">
                <p>{entry.answer.text}</p>
                <p :if={entry.reason} class="text-sm text-alert">
                  Answered by Levelup's rules: {LLM.describe(entry.reason)}.
                </p>
                <button
                  :if={entry.answer.guard == :valid}
                  type="button"
                  phx-click="apply_order"
                  phx-value-entry={entry.id}
                  phx-disable-with="Applying…"
                  class={action_class(:primary)}
                >
                  Apply this order
                </button>
                <p
                  :if={match?({:rejected, _}, entry.answer.guard)}
                  class="rounded-md bg-marker-soft px-3 py-2 text-sm"
                >
                  The advisor suggested a new order, but Levelup kept yours: {elem(
                    entry.answer.guard,
                    1
                  )}.
                </p>
              </div>
            </li>
          </ul>
          <.form
            for={@ask_form}
            phx-submit={JS.push("ask") |> JS.dispatch("levelup:clear", to: "#question")}
            class="mt-4 flex gap-2"
            id="ask-form"
          >
            <label for="question" class="sr-only">Your question</label>
            <input
              id="question"
              name="question"
              type="text"
              value={@ask_form[:question].value}
              autocomplete="off"
              placeholder="Why do I learn Python before RAG?"
              class="min-w-0 flex-1 rounded-md border-rule bg-white"
            />
            <button type="submit" class={action_class(:primary)} phx-disable-with="Asking…">
              Ask
            </button>
          </.form>
          <div
            :if={(suggestions = suggested_questions(@steps)) != []}
            class="mt-3 flex flex-wrap items-center gap-2"
          >
            <span class="text-sm text-slate">Try:</span>
            <button
              :for={question <- suggestions}
              type="button"
              phx-click="ask"
              phx-value-question={question}
              class="rounded-full border border-rule bg-white px-3 py-1 text-sm hover:bg-slate-soft phx-click-loading:opacity-60"
            >
              {question}
            </button>
          </div>
        </section>

        <section id="history" aria-labelledby="history-title" class="scroll-mt-14">
          <h2 id="history-title" class="font-display text-2xl font-bold">How your path changed</h2>
          <ul class="mt-2 divide-y divide-rule">
            <.revision_item :for={revision <- @revisions} revision={revision} />
          </ul>
        </section>
      </div>
    </div>
    """
  end

  # Two one-click questions from the start of the path: why the first step
  # comes first, and why the second comes before the third.
  defp suggested_questions(steps) do
    case steps |> Enum.filter(&Step.open?/1) |> Enum.map(&skill(&1.skill_id)) do
      [first, second, third | _] -> ["Why is #{first} first?", "Why #{second} before #{third}?"]
      [first, second] -> ["Why #{first} before #{second}?"]
      _ -> []
    end
  end

  defp tries(0), do: "not sent"
  defp tries(1), do: "1 try"
  defp tries(n), do: "#{n} tries"

  defp skip_hint(nil, _skill_id), do: nil

  defp skip_hint(%Review{skips: skips}, skill_id) do
    Enum.find_value(skips, fn
      %{skill_id: ^skill_id, reason: reason} -> reason
      _ -> nil
    end)
  end
end
