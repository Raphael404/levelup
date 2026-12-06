defmodule Levelup.Skills.Catalog do
  @moduledoc """
  Loads the skill graph and the curated goals once at boot and keeps them in
  `:persistent_term`.

  The data never changes while the app runs and is read on every request, which
  is the case `:persistent_term` is made for: reads are free, there is no
  process to bottleneck on. This module is a supervision-tree child that does
  its work in `start_link/1` and returns `:ignore`, so a broken data file stops
  the app at boot instead of failing later.
  """

  alias Levelup.Skills.{Goal, Graph}

  @key {__MODULE__, :catalog}

  @enforce_keys [:graph, :goals]
  defstruct [:graph, :goals]

  @type t :: %__MODULE__{graph: Graph.t(), goals: [Goal.t()]}

  @doc false
  def child_spec(opts) do
    %{id: __MODULE__, start: {__MODULE__, :start_link, [opts]}, restart: :transient}
  end

  @doc """
  Loads the catalog into `:persistent_term`. Options:

    * `:skills_path` - defaults to `priv/data/skills.json`
    * `:goals_path` - defaults to `priv/data/goals.json`
  """
  @spec start_link(keyword()) :: :ignore | {:error, term()}
  def start_link(opts \\ []) do
    case load(opts) do
      {:ok, catalog} ->
        :persistent_term.put(@key, catalog)
        :ignore

      {:error, reason} ->
        {:error, {:catalog_load_failed, reason}}
    end
  end

  @doc "Reads and validates both data files."
  @spec load(keyword()) :: {:ok, t()} | {:error, term()}
  def load(opts \\ []) do
    skills_path = Keyword.get_lazy(opts, :skills_path, fn -> data_path("skills.json") end)
    goals_path = Keyword.get_lazy(opts, :goals_path, fn -> data_path("goals.json") end)

    with {:ok, skills_json} <- File.read(skills_path),
         {:ok, graph} <- Graph.from_json(skills_json),
         {:ok, goals_json} <- File.read(goals_path),
         {:ok, goal_maps} <- Jason.decode(goals_json),
         {:ok, goals} <- cast_goals(goal_maps, graph) do
      {:ok, %__MODULE__{graph: graph, goals: goals}}
    end
  end

  @doc "The loaded catalog. Raises if the app hasn't started it."
  @spec get() :: t()
  def get, do: :persistent_term.get(@key)

  defp data_path(file), do: Application.app_dir(:levelup, Path.join(["priv", "data", file]))

  defp cast_goals(maps, graph) when is_list(maps) do
    maps
    |> Enum.reduce_while([], fn map, acc ->
      case Goal.from_map(map, graph) do
        {:ok, goal} -> {:cont, [goal | acc]}
        {:error, _} = error -> {:halt, error}
      end
    end)
    |> case do
      {:error, _} = error -> error
      goals -> {:ok, Enum.reverse(goals)}
    end
  end

  defp cast_goals(_other, _graph), do: {:error, :goals_must_be_a_list}
end
