defmodule Levelup.Skills do
  @moduledoc """
  The skill graph and the goals built on it.

  Everything here reads the boot-time `Levelup.Skills.Catalog`, so calls are
  cheap and side-effect free.
  """

  alias Levelup.Skills.{Catalog, Goal, Graph, Skill}

  @doc "The whole skill graph."
  @spec graph() :: Graph.t()
  def graph, do: Catalog.get().graph

  @doc "All skills, sorted by name."
  @spec list_skills() :: [Skill.t()]
  def list_skills, do: Graph.skills(graph())

  @doc "Looks up a skill by id."
  @spec fetch_skill(Skill.id()) :: {:ok, Skill.t()} | :error
  def fetch_skill(id), do: Graph.fetch(graph(), id)

  @doc "Name of a skill, or `\"Unknown skill\"` for an id outside the graph."
  @spec skill_name(Skill.id()) :: String.t()
  def skill_name(id) do
    case fetch_skill(id) do
      {:ok, %Skill{name: name}} -> name
      :error -> "Unknown skill"
    end
  end

  @doc "True when the id belongs to a skill in the graph."
  @spec skill?(term()) :: boolean()
  def skill?(id) when is_integer(id), do: Graph.member?(graph(), id)
  def skill?(_id), do: false

  @doc """
  Changeset validation: the field must hold the id of a skill in the graph.
  """
  @spec validate_skill_id(Ecto.Changeset.t(), atom()) :: Ecto.Changeset.t()
  def validate_skill_id(changeset, field) do
    Ecto.Changeset.validate_change(changeset, field, fn ^field, id ->
      if skill?(id), do: [], else: [{field, "is not in the skill graph"}]
    end)
  end

  @doc "Searches skills by name."
  @spec search_skills(String.t(), pos_integer()) :: [Skill.t()]
  def search_skills(query, limit \\ 10), do: Graph.search(graph(), query, limit)

  @doc "Curated goals, optionally filtered by kind."
  @spec list_goals(Goal.kind() | :all) :: [Goal.t()]
  def list_goals(kind \\ :all)
  def list_goals(:all), do: Catalog.get().goals
  def list_goals(kind), do: Enum.filter(Catalog.get().goals, &(&1.kind == kind))

  @doc """
  Resolves a goal reference as stored on a profile.

    * `{:role | :project, id}` - a curated goal
    * `{:stack, skill_id}` - "learn this skill"
  """
  @spec fetch_goal({Goal.kind(), String.t() | Skill.id()}) :: {:ok, Goal.t()} | :error
  def fetch_goal({:stack, skill_id}) do
    with {:ok, skill} <- fetch_skill(skill_id), do: {:ok, Goal.for_stack(skill)}
  end

  def fetch_goal({kind, id}) when kind in [:role, :project] do
    Enum.find_value(list_goals(kind), :error, fn
      %Goal{id: ^id} = goal -> {:ok, goal}
      _ -> nil
    end)
  end

  def fetch_goal(_ref), do: :error
end
