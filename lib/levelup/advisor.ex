defmodule Levelup.Advisor do
  @moduledoc """
  The agent feature: an LLM mentor on top of the deterministic engine.

  It changes the experience in three ways:

    * `review/1` - writes a focus and an exercise for every open step, tuned
      to what the learner already knows, and suggests steps to skip;
    * `challenge/2` - answers "why is X before Y?" and may propose a new
      order, which is only offered if it keeps every prerequisite;
    * `interpret_goal/1` - turns a free-text goal ("build a voice assistant")
      into skills from the graph.

  Every function returns `{:ok, result}` when the model's answer was valid,
  or `{:fallback, result, reason}` with a deterministic result when the model
  was unavailable, failed or answered something unusable. Callers never get
  a bare error from the model, so the UI always has something to show.
  """

  alias Levelup.Advisor.{Answer, Fallback, Output, Prompts, Review, Schemas}
  alias Levelup.LLM.Gateway
  alias Levelup.Planning
  alias Levelup.Planning.{Path, Step}
  alias Levelup.Profiles
  alias Levelup.Profiles.Profile
  alias Levelup.Skills
  alias Levelup.Skills.Goal

  @type reason :: Levelup.LLM.error() | :invalid_output
  @type result(t) :: {:ok, t} | {:fallback, t, reason()}

  # How many open steps one review writes notes for. Answer time grows with
  # answer length, so the advisor works on what comes next; the rest of the
  # path is context, and later steps get their notes when they come up.
  @review_window 4

  @typedoc "`:next` reviews the next #{@review_window} open steps (fast), `:all` every open step."
  @type scope :: :next | :all

  @doc """
  Reviews the open steps of the profile's path. With scope `:next` (the
  default) only the next #{@review_window} get notes and the rest of the path
  is context; `:all` writes notes for every open step and takes longer. On
  success, the notes are stored on the steps (they survive replans).
  """
  @spec review(Profile.t(), scope()) :: result(Review.t()) | {:error, :no_goal}
  def review(%Profile{} = profile, scope \\ :next) when scope in [:next, :all] do
    steps = profile |> Planning.list_steps() |> Enum.filter(&Step.open?/1)
    {next, later} = if scope == :all, do: {steps, []}, else: Enum.split(steps, @review_window)

    with {:ok, goal} <- goal(profile) do
      request = Prompts.review(profile, goal, next, later)

      with {:ok, text} <- Gateway.complete(request),
           {:ok, parsed} <- Output.parse(text, Schemas.Review),
           {:ok, review} <- sanitize_review(parsed, next),
           {:ok, _steps} <- Planning.put_advisor_content(profile, review.notes) do
        {:ok, review}
      else
        {:error, %Ecto.Changeset{}} ->
          {:fallback, Fallback.review(steps, profile.daily_minutes), :invalid_output}

        {:error, reason} ->
          {:fallback, Fallback.review(steps, profile.daily_minutes), reason}
      end
    end
  end

  @doc """
  Answers a question about the order of the open steps.
  """
  @spec challenge(Profile.t(), String.t()) :: result(Answer.t()) | {:error, :no_goal}
  def challenge(%Profile{} = profile, question) do
    steps = profile |> Planning.list_steps() |> Enum.filter(&Step.open?/1)

    with {:ok, goal} <- goal(profile) do
      request = Prompts.challenge(profile, goal, steps, question)

      with {:ok, text} <- Gateway.complete(request),
           {:ok, parsed} <- Output.parse(text, Schemas.Challenge) do
        {:ok, guard_proposal(parsed, steps)}
      else
        {:error, reason} -> {:fallback, Fallback.challenge(steps, question), reason}
      end
    end
  end

  @doc """
  Applies an order the advisor proposed. The planner still enforces
  prerequisites, and the change is recorded as a revision.
  """
  @spec apply_order(Profile.t(), [pos_integer()]) ::
          {:ok, map()} | {:error, :no_goal | Ecto.Changeset.t()}
  def apply_order(%Profile{} = profile, order),
    do: Planning.replan(profile, "Advisor reorder", order: order)

  @doc """
  Maps a free-text goal to skill targets from the graph.
  """
  @spec interpret_goal(String.t()) :: result([Goal.Target.t()]) | {:error, :no_match}
  def interpret_goal(text) when is_binary(text) do
    with {:ok, answer} <- Gateway.complete(Prompts.interpret_goal(text)),
         {:ok, parsed} <- Output.parse(answer, Schemas.GoalMapping),
         [_ | _] = targets <- sanitize_targets(parsed.targets) do
      {:ok, targets}
    else
      error -> interpret_fallback(text, fallback_reason(error))
    end
  end

  @doc "Gateway status for the UI (breaker, fault, recent calls, models)."
  @spec status() :: Gateway.status()
  def status, do: Gateway.status()

  @doc "Switches the model the advisor uses (any configured provider)."
  @spec select_model(String.t()) :: :ok | {:error, :unknown_model | :not_configured}
  def select_model(id), do: Gateway.select_model(id)

  defp goal(profile) do
    case Profiles.goal(profile) do
      {:ok, goal} -> {:ok, goal}
      :error -> {:error, :no_goal}
    end
  end

  # Keep only notes and skips for steps that are actually on the path. If the
  # model wrote about none of them, the answer is unusable.
  defp sanitize_review(%Schemas.Review{} = parsed, steps) do
    ids = MapSet.new(steps, & &1.skill_id)
    {notes, dropped} = Enum.split_with(parsed.steps, &MapSet.member?(ids, &1.skill_id))

    if notes == [] and steps != [] do
      {:error, :invalid_output}
    else
      {:ok,
       %Review{
         summary: parsed.summary,
         notes: Map.new(notes, &{&1.skill_id, %{focus: &1.focus, exercise: &1.exercise}}),
         skips:
           for(
             skip <- parsed.skips,
             MapSet.member?(ids, skip.skill_id),
             do: Map.take(skip, [:skill_id, :reason])
           ),
         source: :llm,
         dropped: length(dropped)
       }}
    end
  end

  defp guard_proposal(%Schemas.Challenge{answer: text, proposed_order: nil}, _steps),
    do: %Answer{text: text, guard: :none, source: :llm}

  defp guard_proposal(%Schemas.Challenge{answer: text, proposed_order: order}, steps) do
    guard = proposal_guard(order, Enum.map(steps, & &1.skill_id))

    %Answer{
      text: text,
      proposed_order: if(guard == :valid, do: order),
      guard: guard,
      source: :llm
    }
  end

  defp proposal_guard(same, same), do: :none

  defp proposal_guard(order, current) do
    if Enum.sort(order) == Enum.sort(current) do
      case Path.violations(Skills.graph(), order) do
        [] -> :valid
        violations -> {:rejected, explain_violations(violations)}
      end
    else
      {:rejected, "it didn't list exactly the steps on your path"}
    end
  end

  defp explain_violations([{skill, prerequisite} | _]) do
    "it put #{Skills.skill_name(skill)} before #{Skills.skill_name(prerequisite)}, which it builds on"
  end

  defp sanitize_targets(targets) do
    targets
    |> Enum.filter(&Skills.skill?(&1.skill_id))
    |> Enum.uniq_by(& &1.skill_id)
    |> Enum.take(8)
    |> Enum.map(&%Goal.Target{skill_id: &1.skill_id, level: &1.level})
  end

  defp fallback_reason({:error, reason}), do: reason
  defp fallback_reason(_empty), do: :invalid_output

  defp interpret_fallback(text, reason) do
    case Fallback.interpret_goal(text) do
      [] -> {:error, :no_match}
      targets -> {:fallback, targets, reason}
    end
  end
end
