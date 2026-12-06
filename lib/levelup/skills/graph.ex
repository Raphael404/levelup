defmodule Levelup.Skills.Graph do
  @moduledoc """
  The skill graph as an immutable struct with pure query functions.

  The source data is a forest: every skill has at most one parent. A parent
  that doesn't exist in the data is treated as missing (the skill becomes a
  root), and parent links that would form a cycle are cut, so every function
  here terminates on any input.
  """

  alias Levelup.Skills.Skill

  @enforce_keys [:skills, :children]
  defstruct [:skills, :children]

  @type t :: %__MODULE__{
          skills: %{Skill.id() => Skill.t()},
          children: %{Skill.id() => [Skill.id()]}
        }

  @doc """
  Builds a graph from a list of skills.

  Dangling parent ids are dropped. Duplicate ids keep the first occurrence.
  """
  @spec new([Skill.t()]) :: t()
  def new(skills) when is_list(skills) do
    by_id =
      skills
      |> Enum.uniq_by(& &1.id)
      |> Map.new(&{&1.id, &1})

    by_id =
      by_id
      |> Map.new(fn {id, skill} -> {id, drop_unknown_parent(skill, by_id)} end)
      |> break_cycles()

    %__MODULE__{skills: by_id, children: index_children(by_id)}
  end

  @doc """
  Decodes the JSON array published by the organisers into a graph.
  """
  @spec from_json(String.t()) :: {:ok, t()} | {:error, term()}
  def from_json(json) do
    with {:ok, list} when is_list(list) <- Jason.decode(json),
         {:ok, skills} <- cast_all(list) do
      {:ok, new(skills)}
    else
      {:ok, _not_a_list} -> {:error, :expected_a_list}
      {:error, _reason} = error -> error
    end
  end

  @doc "Looks up a skill by id."
  @spec fetch(t(), Skill.id()) :: {:ok, Skill.t()} | :error
  def fetch(%__MODULE__{skills: skills}, id), do: Map.fetch(skills, id)

  @doc "True when the graph has a skill with this id."
  @spec member?(t(), Skill.id()) :: boolean()
  def member?(%__MODULE__{skills: skills}, id), do: Map.has_key?(skills, id)

  @doc "All skills sorted by name."
  @spec skills(t()) :: [Skill.t()]
  def skills(%__MODULE__{skills: skills}) do
    skills |> Map.values() |> Enum.sort_by(&String.downcase(&1.name))
  end

  @doc """
  Ancestors of a skill, from the root down to the direct parent.

  These are the prerequisites of the skill. Unknown ids have none.
  """
  @spec ancestors(t(), Skill.id()) :: [Skill.id()]
  def ancestors(%__MODULE__{} = graph, id), do: walk_up(graph, id, [])

  @doc "Direct children of a skill."
  @spec children(t(), Skill.id()) :: [Skill.id()]
  def children(%__MODULE__{children: children}, id), do: Map.get(children, id, [])

  @doc """
  Skills that share a parent with the given one (not including itself).

  Root skills have no siblings: two unrelated roots (say SQL and Design)
  aren't related just because neither has a parent.
  """
  @spec siblings(t(), Skill.id()) :: [Skill.id()]
  def siblings(%__MODULE__{} = graph, id) do
    case fetch(graph, id) do
      {:ok, %Skill{parent_id: nil}} -> []
      {:ok, %Skill{parent_id: parent}} -> graph |> children(parent) |> List.delete(id)
      :error -> []
    end
  end

  @doc "Distance from the root: 0 for a root skill."
  @spec depth(t(), Skill.id()) :: non_neg_integer()
  def depth(%__MODULE__{} = graph, id), do: graph |> ancestors(id) |> length()

  @doc """
  Case-insensitive search by name. Prefix matches come before infix matches.
  """
  @spec search(t(), String.t(), pos_integer()) :: [Skill.t()]
  def search(%__MODULE__{} = graph, query, limit \\ 10) do
    needle = query |> String.trim() |> String.downcase()

    if needle == "" do
      []
    else
      graph
      |> skills()
      |> Enum.flat_map(&rank_match(&1, needle))
      |> Enum.sort_by(fn {rank, skill} -> {rank, String.length(skill.name)} end)
      |> Enum.take(limit)
      |> Enum.map(fn {_rank, skill} -> skill end)
    end
  end

  defp rank_match(%Skill{name: name} = skill, needle) do
    hay = String.downcase(name)

    cond do
      hay == needle -> [{0, skill}]
      String.starts_with?(hay, needle) -> [{1, skill}]
      String.contains?(hay, needle) -> [{2, skill}]
      true -> []
    end
  end

  # Prepending while walking up leaves the root first.
  defp walk_up(graph, id, acc) do
    case fetch(graph, id) do
      {:ok, %Skill{parent_id: nil}} -> acc
      {:ok, %Skill{parent_id: parent}} -> walk_up(graph, parent, [parent | acc])
      :error -> acc
    end
  end

  defp drop_unknown_parent(%Skill{parent_id: nil} = skill, _by_id), do: skill

  defp drop_unknown_parent(%Skill{parent_id: parent} = skill, by_id) do
    if Map.has_key?(by_id, parent), do: skill, else: %Skill{skill | parent_id: nil}
  end

  # Cuts the parent link of the first skill found on any cycle, so the
  # result is a forest. The organisers' data has no cycles; this guards
  # against a hand-edited file.
  defp break_cycles(by_id) do
    Enum.reduce(Map.keys(by_id), by_id, fn id, acc ->
      if on_cycle?(acc, id, MapSet.new()),
        do: Map.update!(acc, id, &%Skill{&1 | parent_id: nil}),
        else: acc
    end)
  end

  defp on_cycle?(by_id, id, seen) do
    case by_id do
      %{^id => %Skill{parent_id: nil}} ->
        false

      %{^id => %Skill{parent_id: parent}} ->
        MapSet.member?(seen, parent) or on_cycle?(by_id, parent, MapSet.put(seen, id))

      _ ->
        false
    end
  end

  defp index_children(by_id) do
    by_id
    |> Map.values()
    |> Enum.reject(&is_nil(&1.parent_id))
    |> Enum.sort_by(& &1.name)
    |> Enum.group_by(& &1.parent_id, & &1.id)
  end

  defp cast_all(list) do
    list
    |> Enum.reduce_while([], fn map, acc ->
      case Skill.from_map(map) do
        {:ok, skill} -> {:cont, [skill | acc]}
        {:error, _} = error -> {:halt, error}
      end
    end)
    |> case do
      {:error, _} = error -> error
      skills -> {:ok, Enum.reverse(skills)}
    end
  end
end
