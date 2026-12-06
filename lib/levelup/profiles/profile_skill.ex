defmodule Levelup.Profiles.ProfileSkill do
  @moduledoc """
  A skill a learner already has, with a level and years of experience.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias Levelup.Profiles.Profile
  alias Levelup.Skills
  alias Levelup.Skills.Level

  schema "profile_skills" do
    field :skill_id, :integer
    field :level, Ecto.Enum, values: Level.all(), default: :intermediate
    field :years, :integer, default: 0

    belongs_to :profile, Profile

    timestamps(type: :utc_datetime)
  end

  @type t :: %__MODULE__{}

  @doc false
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(profile_skill, attrs) do
    profile_skill
    |> cast(attrs, [:skill_id, :level, :years])
    |> validate_required([:skill_id, :level, :years])
    |> validate_number(:years, greater_than_or_equal_to: 0, less_than_or_equal_to: 50)
    |> Skills.validate_skill_id(:skill_id)
    |> unique_constraint([:profile_id, :skill_id])
  end
end
