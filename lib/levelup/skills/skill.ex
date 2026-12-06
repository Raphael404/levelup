defmodule Levelup.Skills.Skill do
  @moduledoc """
  A node in the skill graph, as published in `priv/data/skills.json`.

  `parent_id` points at a broader skill. We read it as a prerequisite:
  learn JavaScript before Node.js, Node.js before Next.js.
  """

  @enforce_keys [:id, :name]
  defstruct [:id, :name, :parent_id]

  @type id :: pos_integer()
  @type t :: %__MODULE__{id: id(), name: String.t(), parent_id: id() | nil}

  @doc "Builds a skill from a decoded JSON object."
  @spec from_map(map()) :: {:ok, t()} | {:error, {:invalid_skill, map()}}
  def from_map(%{"id" => id, "name" => name} = map)
      when is_integer(id) and id > 0 and is_binary(name) do
    {:ok, %__MODULE__{id: id, name: name, parent_id: parent(map["parent_id"])}}
  end

  def from_map(other), do: {:error, {:invalid_skill, other}}

  defp parent(id) when is_integer(id) and id > 0, do: id
  defp parent(_), do: nil
end
