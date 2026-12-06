defmodule Levelup.Planning.Path do
  @moduledoc """
  Turns a gap into an ordered learning path. Pure functions only.

  ## Ordering

  A path must never put a skill before one of its prerequisites. Within that
  rule it follows a *preferred order* (the previous path, the goal order, or
  the advisor's suggestion), so paths stay stable when they're rebuilt.

  Each skill gets an effective priority: the best (lowest) preferred index of
  itself and of every skill in the set that depends on it. A prerequisite
  therefore moves up to just before the first skill that needs it. Sorting by
  `{effective priority, depth, own priority}` is then a valid topological
  order, because a prerequisite never has a worse effective priority than its
  dependants and always has a smaller depth.

  ## Estimates

  Hours per target level: beginner 4, intermediate 10, advanced 20, expert 35.
  A level-up costs the difference between levels (at least 2 hours). A skill
  that transfers from a known sibling costs half. Steps are split into
  sessions of the learner's daily time budget.
  """

  alias Levelup.Planning.Gap
  alias Levelup.Skills.{Graph, Level, Skill}

  defmodule Entry do
    @moduledoc "A planned step before it is stored."

    @enforce_keys [:skill_id, :kind, :reason, :target_level, :estimate_minutes, :sessions]
    defstruct [
      :skill_id,
      :kind,
      :reason,
      :target_level,
      :current_level,
      :transfer_from,
      :estimate_minutes,
      :sessions
    ]

    @type t :: %__MODULE__{
            skill_id: Skill.id(),
            kind: :learn | :level_up,
            reason: Gap.Item.reason(),
            target_level: Level.t(),
            current_level: Level.t() | nil,
            transfer_from: Skill.id() | nil,
            estimate_minutes: pos_integer(),
            sessions: pos_integer()
          }
  end

  @hours %{beginner: 4, intermediate: 10, advanced: 20, expert: 35}

  @doc """
  Builds path entries from a gap.

  Options:

    * `:daily_minutes` - session length (default 20)
    * `:order` - preferred skill order (default: the gap's own order)
  """
  @spec build(Graph.t(), Gap.t(), keyword()) :: [Entry.t()]
  def build(%Graph{} = graph, %Gap{items: items}, opts \\ []) do
    daily = Keyword.get(opts, :daily_minutes, 20)
    by_id = Map.new(items, &{&1.skill_id, &1})
    ids = Enum.map(items, & &1.skill_id)
    preferred = Keyword.get(opts, :order, ids)

    graph
    |> order(ids, preferred)
    |> Enum.map(&entry(Map.fetch!(by_id, &1), daily))
  end

  @doc """
  Orders `ids` so prerequisites come first, as close to `preferred` as
  that allows. Ids missing from `preferred` keep their relative order after
  the preferred ones.
  """
  @spec order(Graph.t(), [Skill.id()], [Skill.id()]) :: [Skill.id()]
  def order(%Graph{} = graph, ids, preferred) do
    set = MapSet.new(ids)
    base = base_priorities(ids, preferred)

    effective =
      Enum.reduce(ids, base, fn id, acc ->
        graph
        |> Graph.ancestors(id)
        |> Enum.filter(&MapSet.member?(set, &1))
        |> Enum.reduce(acc, fn ancestor, acc -> Map.update!(acc, ancestor, &min(&1, base[id])) end)
      end)

    ids
    |> Enum.uniq()
    |> Enum.sort_by(&{effective[&1], Graph.depth(graph, &1), base[&1]})
  end

  @doc """
  Pairs `{skill, prerequisite}` where the skill comes before its
  prerequisite in `ids`. Empty for a valid order.
  """
  @spec violations(Graph.t(), [Skill.id()]) :: [{Skill.id(), Skill.id()}]
  def violations(%Graph{} = graph, ids) do
    position = ids |> Enum.with_index() |> Map.new()

    for id <- ids,
        prerequisite <- Graph.ancestors(graph, id),
        Map.has_key?(position, prerequisite),
        position[prerequisite] > position[id],
        do: {id, prerequisite}
  end

  @doc """
  What changed between two orders of skill ids.

    * `added` / `removed` - ids only in the new / old order
    * `moved` - ids in both that left the longest run of skills whose
      relative order is unchanged (a Myers diff over the shared ids)
  """
  @spec diff([Skill.id()], [Skill.id()]) :: %{
          added: [Skill.id()],
          removed: [Skill.id()],
          moved: [Skill.id()]
        }
  def diff(old, new) do
    old_set = MapSet.new(old)
    new_set = MapSet.new(new)
    kept_old = Enum.filter(old, &MapSet.member?(new_set, &1))
    kept_new = Enum.filter(new, &MapSet.member?(old_set, &1))

    moved =
      kept_old
      |> List.myers_difference(kept_new)
      |> Keyword.get_values(:ins)
      |> List.flatten()

    %{
      added: Enum.reject(new, &MapSet.member?(old_set, &1)),
      removed: Enum.reject(old, &MapSet.member?(new_set, &1)),
      moved: moved
    }
  end

  @doc "True when a diff from `diff/2` has no changes."
  @spec unchanged?(map()) :: boolean()
  def unchanged?(%{added: [], removed: [], moved: []}), do: true
  def unchanged?(_diff), do: false

  @doc """
  Estimated minutes for a gap item.

      iex> alias Levelup.Planning.Gap.Item
      iex> Levelup.Planning.Path.estimate_minutes(%Item{skill_id: 1, reason: :missing, target_level: :intermediate})
      600
      iex> Levelup.Planning.Path.estimate_minutes(%Item{skill_id: 1, reason: :missing, target_level: :intermediate, transfer_from: 2})
      300
      iex> Levelup.Planning.Path.estimate_minutes(%Item{skill_id: 1, reason: :level_up, target_level: :advanced, current_level: :intermediate})
      600
  """
  @spec estimate_minutes(Gap.Item.t()) :: pos_integer()
  def estimate_minutes(%Gap.Item{reason: :level_up, target_level: target, current_level: current}) do
    to_minutes(max(@hours[target] - @hours[current], 2))
  end

  def estimate_minutes(%Gap.Item{target_level: target, transfer_from: nil}),
    do: to_minutes(@hours[target])

  def estimate_minutes(%Gap.Item{target_level: target}), do: to_minutes(@hours[target] / 2)

  defp to_minutes(hours), do: round(hours * 60)

  defp entry(%Gap.Item{} = item, daily) do
    minutes = estimate_minutes(item)

    %Entry{
      skill_id: item.skill_id,
      kind: if(item.reason == :level_up, do: :level_up, else: :learn),
      reason: item.reason,
      target_level: item.target_level,
      current_level: item.current_level,
      transfer_from: item.transfer_from,
      estimate_minutes: minutes,
      sessions: max(ceil(minutes / daily), 1)
    }
  end

  defp base_priorities(ids, preferred) do
    preferred_index =
      preferred
      |> Enum.uniq()
      |> Enum.with_index()
      |> Map.new()

    offset = map_size(preferred_index)

    ids
    |> Enum.with_index()
    |> Map.new(fn {id, index} -> {id, Map.get(preferred_index, id, offset + index)} end)
  end
end
