defmodule Levelup.Advisor.Fallback do
  @moduledoc """
  Deterministic answers for when the model is off, failing or wrong.

  They are built from the same graph and path the model sees, so they are
  less personal but never wrong about prerequisites.
  """

  alias Levelup.Advisor.{Answer, Review}
  alias Levelup.Planning.Step
  alias Levelup.Skills
  alias Levelup.Skills.{Goal, Graph}

  @doc "A summary of the path and skip hints from skill transfer."
  @spec review([Step.t()], pos_integer()) :: Review.t()
  def review(steps, daily_minutes) do
    sessions = steps |> Enum.map(&Step.sessions_left/1) |> Enum.sum()
    hours = Float.round(sessions * daily_minutes / 60, 1)

    %Review{
      summary:
        "#{length(steps)} steps left, about #{hours} hours: #{sessions} sessions of " <>
          "#{daily_minutes} minutes. Prerequisites come first, and steps that build " <>
          "on a skill you already know are shorter.",
      notes: %{},
      skips:
        for %Step{transfer_from: from, skill_id: id} <- steps, is_integer(from) do
          %{
            skill_id: id,
            reason:
              "You know #{Skills.skill_name(from)}: skim what overlaps and spend the " <>
                "time on what's different."
          }
        end,
      source: :engine
    }
  end

  @doc """
  Explains the order from the graph. If the question names two skills on the
  path, says whether one depends on the other.
  """
  @spec challenge([Step.t()], String.t()) :: Answer.t()
  def challenge(steps, question) do
    graph = Skills.graph()

    text =
      case mentioned(steps, question) do
        [first, second | _] -> explain_pair(graph, first, second)
        _ -> general_rules()
      end

    %Answer{text: text, proposed_order: nil, guard: :none, source: :engine}
  end

  @synonyms %{
    "llm" => [1574, 558, 559],
    "chatbot" => [1319, 558, 559],
    "agent" => [1574, 559],
    "frontend" => [9, 26, 22, 21],
    "backend" => [221, 377, 92],
    "cloud" => [17, 13],
    "devops" => [177, 13, 1183],
    "mobile" => [388, 42],
    "data" => [75, 92, 173],
    "test" => [386, 414]
  }

  @doc """
  Maps free text to goal targets by matching skill names and a few common
  words (for example "chatbot" or "llm").
  """
  @spec interpret_goal(String.t()) :: [Goal.Target.t()]
  def interpret_goal(text) do
    lowered = String.downcase(text)
    words = ~r/[a-z0-9+#.]+/ |> Regex.scan(lowered) |> List.flatten() |> MapSet.new()

    by_name =
      for skill <- Skills.list_skills(), name_mentioned?(skill.name, lowered, words), do: skill.id

    by_synonym =
      Enum.flat_map(@synonyms, fn {word, ids} -> if word in words, do: ids, else: [] end)

    (by_name ++ by_synonym)
    |> Enum.uniq()
    |> Enum.filter(&Skills.skill?/1)
    |> Enum.take(8)
    |> Enum.map(&%Goal.Target{skill_id: &1, level: :intermediate})
  end

  defp name_mentioned?(name, lowered, words) do
    lowered_name = String.downcase(name)

    if String.length(lowered_name) <= 3,
      do: lowered_name in words,
      else: mention_index(lowered, lowered_name) != nil
  end

  # Skills named in the question, in the order they are mentioned.
  defp mentioned(steps, question) do
    lowered = String.downcase(question)

    steps
    |> Enum.map(
      &{&1.skill_id, mention_index(lowered, String.downcase(Skills.skill_name(&1.skill_id)))}
    )
    |> Enum.reject(fn {_id, index} -> is_nil(index) end)
    |> Enum.sort_by(fn {_id, index} -> index end)
    |> Enum.map(fn {id, _index} -> id end)
  end

  # Position of `name` as a whole word in `text`, or nil.
  defp mention_index(text, name) do
    pattern = ~r/(?<![a-z0-9])#{Regex.escape(name)}(?![a-z0-9])/u

    case Regex.run(pattern, text, return: :index) do
      [{index, _length}] -> index
      nil -> nil
    end
  end

  defp explain_pair(graph, a, b) do
    {name_a, name_b} = {Skills.skill_name(a), Skills.skill_name(b)}

    cond do
      a in Graph.ancestors(graph, b) ->
        "#{name_b} builds on #{name_a} in the skill graph, so #{name_a} comes first. " <>
          "Skipping ahead would mean learning #{name_a} anyway, inside a harder topic."

      b in Graph.ancestors(graph, a) ->
        "#{name_a} builds on #{name_b} in the skill graph, so #{name_b} comes first."

      true ->
        "#{name_a} and #{name_b} don't depend on each other. They follow the order of " <>
          "your goal, so you can do either first: skip ahead and log sessions on the one " <>
          "you prefer."
    end
  end

  defp general_rules do
    "The order follows two rules: a skill never comes before the skill it builds on, " <>
      "and otherwise it follows the order of your goal. Ask about two skills by name " <>
      "and I'll tell you whether one depends on the other."
  end
end
