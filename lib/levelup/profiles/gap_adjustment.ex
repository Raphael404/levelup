defmodule Levelup.Profiles.GapAdjustment do
  @moduledoc """
  A manual change to the gap analysis: the learner adds a skill the goal
  didn't ask for, or removes one they don't want to learn.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias Levelup.Profiles.Profile
  alias Levelup.Skills

  schema "gap_adjustments" do
    field :skill_id, :integer
    field :action, Ecto.Enum, values: [:add, :remove]

    belongs_to :profile, Profile

    timestamps(type: :utc_datetime)
  end

  @type t :: %__MODULE__{}

  @doc false
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(adjustment, attrs) do
    adjustment
    |> cast(attrs, [:skill_id, :action])
    |> validate_required([:skill_id, :action])
    |> Skills.validate_skill_id(:skill_id)
    |> unique_constraint([:profile_id, :skill_id])
  end
end
