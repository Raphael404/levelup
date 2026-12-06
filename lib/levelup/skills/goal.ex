defmodule Levelup.Skills.Goal do
  @moduledoc """
  A destination: a role, a project or a new stack, described by the skills it
  needs and the level each one needs.

  Roles and projects are curated in `priv/data/goals.json`. A stack goal is
  built on the fly from any skill in the graph. A custom goal comes from free
  text, mapped to skills by the advisor.
  """

  alias Levelup.Skills.{Graph, Level, Skill}

  defmodule Target do
    @moduledoc "One skill a goal needs, at a minimum level."
    @enforce_keys [:skill_id, :level]
    defstruct [:skill_id, :level]

    @type t :: %__MODULE__{skill_id: Skill.id(), level: Level.t()}
  end

  @enforce_keys [:id, :kind, :name, :targets]
  defstruct [:id, :kind, :name, :targets, description: ""]

  @type kind :: :role | :project | :stack | :custom
  @type t :: %__MODULE__{
          id: String.t(),
          kind: kind(),
          name: String.t(),
          description: String.t(),
          targets: [Target.t()]
        }

  @kinds %{"role" => :role, "project" => :project}

  @doc """
  Builds a curated goal from a decoded JSON object, checking every skill id
  against the graph.
  """
  @spec from_map(map(), Graph.t()) :: {:ok, t()} | {:error, term()}
  def from_map(%{"id" => id, "kind" => kind, "name" => name, "targets" => targets} = map, graph)
      when is_map_key(@kinds, kind) and is_list(targets) do
    with {:ok, targets} <- cast_targets(targets, graph) do
      {:ok,
       %__MODULE__{
         id: id,
         kind: Map.fetch!(@kinds, kind),
         name: name,
         description: Map.get(map, "description", ""),
         targets: targets
       }}
    end
  end

  def from_map(other, _graph), do: {:error, {:invalid_goal, other}}

  @doc """
  A "learn this stack" goal for a single skill at `:intermediate`.
  """
  @spec for_stack(Skill.t()) :: t()
  def for_stack(%Skill{id: id, name: name}) do
    %__MODULE__{
      id: "stack-#{id}",
      kind: :stack,
      name: "Learn #{name}",
      description: "Get productive in #{name}.",
      targets: [%Target{skill_id: id, level: :intermediate}]
    }
  end

  @doc """
  A goal from free text whose skills were chosen by the advisor (or the
  keyword fallback).
  """
  @spec custom(String.t(), [Target.t()]) :: t()
  def custom(text, targets) do
    %__MODULE__{
      id: "custom",
      kind: :custom,
      name: text,
      description: "Your own goal.",
      targets: targets
    }
  end

  @doc "Skill ids the goal targets directly, in goal order."
  @spec skill_ids(t()) :: [Skill.id()]
  def skill_ids(%__MODULE__{targets: targets}), do: Enum.map(targets, & &1.skill_id)

  defp cast_targets(targets, graph) do
    targets
    |> Enum.reduce_while([], fn target, acc ->
      case cast_target(target, graph) do
        {:ok, target} -> {:cont, [target | acc]}
        :error -> {:halt, {:error, {:invalid_target, target}}}
      end
    end)
    |> case do
      {:error, _} = error -> error
      targets -> {:ok, Enum.reverse(targets)}
    end
  end

  defp cast_target(%{"skill_id" => id, "level" => level}, graph) do
    with true <- Graph.member?(graph, id),
         {:ok, level} <- Level.cast(level) do
      {:ok, %Target{skill_id: id, level: level}}
    else
      _ -> :error
    end
  end

  defp cast_target(_target, _graph), do: :error
end
