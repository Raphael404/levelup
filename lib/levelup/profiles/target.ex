defmodule Levelup.Profiles.Target do
  @moduledoc """
  Embedded skill target of a custom goal (stored as JSON on the profile).
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias Levelup.Skills
  alias Levelup.Skills.Level

  @primary_key false
  embedded_schema do
    field :skill_id, :integer
    field :level, Ecto.Enum, values: Level.all(), default: :intermediate
  end

  @type t :: %__MODULE__{}

  @doc false
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(target, attrs) do
    target
    |> cast(attrs, [:skill_id, :level])
    |> validate_required([:skill_id, :level])
    |> Skills.validate_skill_id(:skill_id)
  end
end
