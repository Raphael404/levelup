defmodule Levelup.Planning.Gap do
  @moduledoc """
  Gap analysis: which skills a learner still needs for their goal, and why.

  Pure functions over the skill graph, so the rules are easy to test and to
  explain:

    1. A goal needs its target skills at their target level.
    2. Every target needs its ancestors in the graph at least at `:beginner`
       (prerequisites).
    3. Knowing a skill at `:intermediate` or above implies its ancestors at
       `:beginner` (someone fluent in React.js knows some JavaScript).
    4. A known level that meets the requirement covers it; a lower one becomes
       a `:level_up`; no level at all is `:missing` (or `:prerequisite`).
    5. A missing skill with a known sibling under the same parent can
       transfer from it (React.js → Vue.js), which halves its estimate.
    6. The learner can add skills (`:added`) and remove any skill.
  """

  alias Levelup.Skills.{Goal, Graph, Level, Skill}

  defmodule Item do
    @moduledoc "One skill in the gap, with the reason it's there."

    @enforce_keys [:skill_id, :reason, :target_level]
    defstruct [:skill_id, :reason, :target_level, :current_level, :transfer_from, required_by: []]

    @type reason :: :missing | :level_up | :prerequisite | :added
    @type t :: %__MODULE__{
            skill_id: Skill.id(),
            reason: reason(),
            target_level: Level.t(),
            current_level: Level.t() | nil,
            transfer_from: Skill.id() | nil,
            required_by: [Skill.id()]
          }
  end

  @enforce_keys [:items, :covered, :removed]
  defstruct [:items, :covered, :removed]

  @typedoc """
  * `items` - skills to learn, prerequisites before the skills that need them
  * `covered` - required skills the learner already has at the right level
  * `removed` - required skills the learner chose to leave out
  """
  @type t :: %__MODULE__{items: [Item.t()], covered: [Skill.id()], removed: [Skill.id()]}

  @type known :: %{Skill.id() => Level.t()}
  @type adjustments :: %{add: [Skill.id()], remove: [Skill.id()]}

  @doc """
  Runs the gap analysis.

  `known` maps skill ids to the learner's level. `adjustments` holds skill
  ids the learner added to or removed from the gap.
  """
  @spec analyse(Graph.t(), Goal.t(), known(), adjustments()) :: t()
  def analyse(%Graph{} = graph, %Goal{} = goal, known, adjustments \\ %{add: [], remove: []}) do
    known = with_implied_levels(graph, known)
    removed = MapSet.new(adjustments.remove)

    {requirements, dropped} =
      graph
      |> requirements(goal.targets, adjustments.add)
      |> Enum.split_with(fn {id, _req} -> not MapSet.member?(removed, id) end)

    {items, covered} =
      Enum.reduce(requirements, {[], []}, fn {id, req}, {items, covered} ->
        case classify(id, req, known) do
          :covered -> {items, [id | covered]}
          {reason, current} -> {[item(graph, id, req, reason, current, known) | items], covered}
        end
      end)

    %__MODULE__{
      items: Enum.reverse(items),
      covered: Enum.reverse(covered),
      removed: Enum.map(dropped, &elem(&1, 0))
    }
  end

  @doc "Skill ids in the gap, in order."
  @spec skill_ids(t()) :: [Skill.id()]
  def skill_ids(%__MODULE__{items: items}), do: Enum.map(items, & &1.skill_id)

  # Ordered list of {skill_id, %{level, kind, required_by}}. Ancestors come
  # first, then the skill itself, in goal order, then added skills.
  defp requirements(graph, targets, added) do
    goal_reqs = Enum.map(targets, &{&1.skill_id, &1.level, :goal})
    added_reqs = Enum.map(added, &{&1, :intermediate, :added})

    {order, reqs} =
      Enum.reduce(goal_reqs ++ added_reqs, {[], %{}}, fn {id, level, kind}, acc ->
        prerequisites =
          graph
          |> Graph.ancestors(id)
          |> Enum.map(&{&1, :beginner, {:prerequisite, id}})

        Enum.reduce(prerequisites ++ [{id, level, kind}], acc, &put_requirement/2)
      end)

    order
    |> Enum.reverse()
    |> Enum.map(&{&1, Map.fetch!(reqs, &1)})
  end

  defp put_requirement({id, level, kind}, {order, reqs}) do
    case reqs do
      %{^id => existing} ->
        {order, Map.put(reqs, id, merge_requirement(existing, level, kind))}

      %{} ->
        {[id | order], Map.put(reqs, id, new_requirement(level, kind))}
    end
  end

  defp new_requirement(level, {:prerequisite, of}),
    do: %{level: level, kind: :prerequisite, required_by: [of]}

  defp new_requirement(level, kind), do: %{level: level, kind: kind, required_by: []}

  # A skill can be both a goal target and someone's prerequisite. The higher
  # level wins, and an explicit goal or add beats "only a prerequisite".
  defp merge_requirement(existing, level, kind) do
    level = if Level.meets?(level, existing.level), do: level, else: existing.level

    case kind do
      {:prerequisite, of} -> %{existing | level: level, required_by: existing.required_by ++ [of]}
      :goal -> %{existing | level: level, kind: :goal}
      :added when existing.kind == :goal -> %{existing | level: level}
      :added -> %{existing | level: level, kind: :added}
    end
  end

  defp classify(id, %{level: target}, known) do
    case Map.fetch(known, id) do
      {:ok, current} -> if Level.meets?(current, target), do: :covered, else: {:level_up, current}
      :error -> {:missing, nil}
    end
  end

  defp item(graph, id, req, reason, current, known) do
    %Item{
      skill_id: id,
      reason: item_reason(reason, req.kind),
      target_level: req.level,
      current_level: current,
      required_by: Enum.uniq(req.required_by),
      transfer_from: if(reason == :missing, do: transfer_from(graph, id, known))
    }
  end

  defp item_reason(:level_up, _kind), do: :level_up
  defp item_reason(:missing, :prerequisite), do: :prerequisite
  defp item_reason(:missing, :added), do: :added
  defp item_reason(:missing, :goal), do: :missing

  # The strongest known sibling at intermediate or above, if any.
  defp transfer_from(graph, id, known) do
    graph
    |> Graph.siblings(id)
    |> Enum.filter(&(Map.has_key?(known, &1) and Level.meets?(known[&1], :intermediate)))
    |> Enum.max_by(&Level.rank(known[&1]), fn -> nil end)
  end

  defp with_implied_levels(graph, known) do
    Enum.reduce(known, known, fn {id, level}, acc ->
      if Level.meets?(level, :intermediate) do
        graph
        |> Graph.ancestors(id)
        |> Enum.reduce(acc, &Map.put_new(&2, &1, :beginner))
      else
        acc
      end
    end)
  end
end
