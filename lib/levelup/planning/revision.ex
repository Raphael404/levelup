defmodule Levelup.Planning.Revision do
  @moduledoc """
  A record of how a learner's path changed and why: which skills were added,
  removed or moved when it was rebuilt.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias Levelup.Profiles.Profile

  schema "path_revisions" do
    field :number, :integer
    field :reason, :string
    field :added, {:array, :integer}, default: []
    field :removed, {:array, :integer}, default: []
    field :moved, {:array, :integer}, default: []

    belongs_to :profile, Profile

    timestamps(type: :utc_datetime, updated_at: false)
  end

  @type t :: %__MODULE__{}

  @doc false
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(revision, attrs) do
    revision
    |> cast(attrs, [:number, :reason, :added, :removed, :moved])
    |> validate_required([:number, :reason])
    |> validate_length(:reason, max: 200)
    |> unique_constraint([:profile_id, :number])
  end
end
