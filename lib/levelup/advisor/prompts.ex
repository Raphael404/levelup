defmodule Levelup.Advisor.Prompts do
  @moduledoc """
  Builds the requests the advisor sends. Context is passed as compact JSON
  with skill ids and names, and every prompt states the exact JSON shape to
  return, so the answer can be validated by `Levelup.Advisor.Schemas`.

  Only skill names, levels, years and the goal are sent: no names of people
  or any other personal data.
  """

  alias Levelup.LLM.Request
  alias Levelup.Planning.Step
  alias Levelup.Profiles.Profile
  alias Levelup.Skills
  alias Levelup.Skills.{Goal, Graph}

  @system """
  You are Levelup's learning advisor: a senior engineer who mentors developers
  moving into a new stack. You are direct, concrete and brief. You only ever
  answer with one JSON object, no prose before or after it. Use only the skill
  ids you are given.
  """

  @doc """
  Asks for notes on the `next` open steps. The `later` steps are sent by name
  only, so the summary can speak to the whole path without the model writing
  notes for all of it.
  """
  @spec review(Profile.t(), Goal.t(), [Step.t()], [Step.t()]) :: Request.t()
  def review(profile, goal, next, later \\ []) do
    context = %{
      goal: goal_context(goal),
      known_skills: known_context(profile),
      daily_minutes: profile.daily_minutes,
      next_steps: Enum.map(next, &step_context/1),
      later_steps: Enum.map(later, &Skills.skill_name(&1.skill_id))
    }

    request(
      """
      Review the next steps of this learning path.

      #{Jason.encode!(context)}

      For every step in "next_steps", write a focus (what to concentrate on,
      one or two short sentences, using what the learner already knows) and
      one concrete exercise that fits in a few sessions. If the learner's
      experience makes one of those steps skippable or much shorter, add it to
      "skips" with a one-sentence reason. Write a summary of at most 2
      sentences about the path as a whole, "later_steps" included.

      Return exactly:
      {"summary": "...", "steps": [{"skill_id": 1, "focus": "...", "exercise": "..."}], "skips": [{"skill_id": 1, "reason": "..."}]}
      """,
      review_tokens(length(next))
    )
  end

  @doc """
  Token budget for a review: every step gets a focus and an exercise, so a
  fixed budget cuts long reviews off mid-answer.

      iex> Levelup.Advisor.Prompts.review_tokens(3)
      1500
      iex> Levelup.Advisor.Prompts.review_tokens(12)
      3000
      iex> Levelup.Advisor.Prompts.review_tokens(40)
      6000
  """
  @spec review_tokens(non_neg_integer()) :: pos_integer()
  def review_tokens(step_count), do: (600 + 200 * step_count) |> max(1_500) |> min(6_000)

  @doc "Asks the advisor to answer a question about the order of the path."
  @spec challenge(Profile.t(), Goal.t(), [Step.t()], String.t()) :: Request.t()
  def challenge(profile, goal, steps, question) do
    context = %{
      goal: goal_context(goal),
      known_skills: known_context(profile),
      current_order:
        Enum.map(steps, &%{skill_id: &1.skill_id, name: Skills.skill_name(&1.skill_id)}),
      prerequisites: prerequisite_pairs(steps)
    }

    request("""
    The learner questions the order of their learning path.

    #{Jason.encode!(context)}

    Question: #{String.slice(question, 0, 500)}

    Answer in at most 4 sentences. Defend the current order if it is right,
    using the prerequisites. If a different order would serve the goal
    better, set "proposed_order" to the full list of the same skill ids in
    the new order; a skill must never come before a skill it requires.
    Otherwise set "proposed_order" to null.

    Return exactly:
    {"answer": "...", "proposed_order": [1, 2, 3] or null}
    """)
  end

  @doc "Asks the advisor to map a free-text goal onto graph skills."
  @spec interpret_goal(String.t()) :: Request.t()
  def interpret_goal(text) do
    catalog = Enum.map(Skills.list_skills(), &[&1.id, &1.name])

    request(
      """
      Map this learning goal onto skills from the catalog.

      Goal: #{String.slice(text, 0, 300)}

      Catalog as [id, name]: #{Jason.encode!(catalog)}

      Pick the 3 to 8 skills that matter most for the goal, with the level
      needed (beginner, intermediate, advanced or expert). Use only catalog ids.

      Return exactly:
      {"targets": [{"skill_id": 1, "level": "intermediate"}]}
      """,
      600
    )
  end

  defp request(content, max_tokens \\ 1_500) do
    %Request{
      system: @system,
      messages: [%{role: :user, content: content}],
      max_tokens: max_tokens
    }
  end

  defp prerequisite_pairs(steps) do
    graph = Skills.graph()
    ids = MapSet.new(steps, & &1.skill_id)

    for step <- steps,
        parent <- Graph.ancestors(graph, step.skill_id),
        MapSet.member?(ids, parent),
        do: %{skill_id: step.skill_id, requires: parent}
  end

  defp goal_context(%Goal{} = goal) do
    %{
      name: goal.name,
      kind: goal.kind,
      targets: Enum.map(goal.targets, &%{skill: Skills.skill_name(&1.skill_id), level: &1.level})
    }
  end

  defp known_context(%Profile{skills: skills}) do
    Enum.map(skills, &%{skill: Skills.skill_name(&1.skill_id), level: &1.level, years: &1.years})
  end

  defp step_context(%Step{} = step) do
    %{
      skill_id: step.skill_id,
      name: Skills.skill_name(step.skill_id),
      reason: step.reason,
      target_level: step.target_level,
      current_level: step.current_level,
      transfers_from: step.transfer_from && Skills.skill_name(step.transfer_from),
      sessions: step.sessions
    }
  end
end
