defmodule Levelup.Profiles.Profile do
  @moduledoc """
  A learner: what they know, where they want to go and how much time they
  have each day.

  The goal is stored as a reference, not a copy: `goal_kind` plus `goal_ref`
  (a curated goal id, or a skill id for a stack goal). Custom goals keep the
  user's text and the skills it was mapped to in `custom_targets`.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias Levelup.Profiles.{GapAdjustment, ProfileSkill, Target}
  alias Levelup.Skills

  @goal_kinds [:role, :project, :stack, :custom]

  schema "profiles" do
    field :name, :string
    field :goal_kind, Ecto.Enum, values: @goal_kinds
    field :goal_ref, :string
    field :goal_text, :string
    field :daily_minutes, :integer, default: 20

    embeds_many :custom_targets, Target, on_replace: :delete

    has_many :skills, ProfileSkill, on_replace: :delete, preload_order: [asc: :inserted_at]
    has_many :gap_adjustments, GapAdjustment, on_replace: :delete

    timestamps(type: :utc_datetime)
  end

  @type t :: %__MODULE__{}

  @doc """
  Changeset for the profile form: name, goal, daily time and known skills.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(profile, attrs) do
    profile
    |> cast(attrs, [:name, :goal_kind, :goal_ref, :goal_text, :daily_minutes])
    |> validate_required([:name, :goal_kind])
    |> validate_length(:name, max: 80)
    |> validate_number(:daily_minutes, greater_than_or_equal_to: 10, less_than_or_equal_to: 480)
    |> validate_goal()
    |> cast_assoc(:skills,
      with: &ProfileSkill.changeset/2,
      sort_param: :skills_sort,
      drop_param: :skills_drop
    )
    |> validate_unique_skills()
  end

  @doc """
  Changeset that stores the skills a free-text goal was mapped to.
  """
  @spec custom_goal_changeset(t(), String.t(), [map()]) :: Ecto.Changeset.t()
  def custom_goal_changeset(profile, text, targets) do
    profile
    |> change(goal_kind: :custom, goal_ref: nil, goal_text: text)
    |> put_embed(:custom_targets, targets)
    |> validate_has_targets()
  end

  defp validate_has_targets(changeset) do
    case get_field(changeset, :custom_targets) do
      [] -> add_error(changeset, :custom_targets, "no matching skills found")
      _targets -> changeset
    end
  end

  defp validate_goal(changeset) do
    case get_field(changeset, :goal_kind) do
      kind when kind in [:role, :project] -> validate_goal_ref(changeset, kind)
      :stack -> validate_stack_ref(changeset)
      :custom -> changeset |> validate_required([:goal_text]) |> reset_targets_on_new_text()
      nil -> changeset
    end
  end

  # New words need a new mapping to skills; the advisor redoes it.
  defp reset_targets_on_new_text(changeset) do
    if get_change(changeset, :goal_text),
      do: put_embed(changeset, :custom_targets, []),
      else: changeset
  end

  defp validate_goal_ref(changeset, kind) do
    changeset
    |> validate_required(:goal_ref, message: "pick a goal")
    |> validate_change(:goal_ref, fn :goal_ref, ref ->
      case Skills.fetch_goal({kind, ref}) do
        {:ok, _goal} -> []
        :error -> [goal_ref: "is not a known #{kind}"]
      end
    end)
  end

  defp validate_stack_ref(changeset) do
    changeset
    |> validate_required(:goal_ref, message: "pick a stack")
    |> validate_change(:goal_ref, fn :goal_ref, ref ->
      if known_skill_ref?(ref), do: [], else: [goal_ref: "is not a known skill"]
    end)
  end

  defp known_skill_ref?(ref) do
    case Integer.parse(ref) do
      {id, ""} -> Skills.skill?(id)
      _ -> false
    end
  end

  # The unique index catches duplicates on insert; this gives the form a
  # readable error before that.
  defp validate_unique_skills(changeset) do
    ids =
      changeset
      |> get_assoc(:skills, :changeset)
      |> Enum.reject(&(&1.action in [:replace, :delete]))
      |> Enum.map(&get_field(&1, :skill_id))
      |> Enum.reject(&is_nil/1)

    if length(ids) == length(Enum.uniq(ids)),
      do: changeset,
      else: add_error(changeset, :skills, "lists the same skill twice")
  end
end
