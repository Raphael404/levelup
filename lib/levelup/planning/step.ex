defmodule Levelup.Planning.Step do
  @moduledoc """
  One step of a learner's path: a skill to learn or level up, split into
  sessions that fit the daily time budget.

  Status moves `:pending → :in_progress → :done`, or to `:skipped` at any
  point; `reopen` sends it back to `:pending`.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias Levelup.Profiles.Profile
  alias Levelup.Skills.Level

  @statuses [:pending, :in_progress, :done, :skipped]

  schema "steps" do
    field :skill_id, :integer
    field :position, :integer
    field :kind, Ecto.Enum, values: [:learn, :level_up]
    field :reason, Ecto.Enum, values: [:missing, :level_up, :prerequisite, :added]
    field :target_level, Ecto.Enum, values: Level.all()
    field :current_level, Ecto.Enum, values: Level.all()
    field :transfer_from, :integer
    field :estimate_minutes, :integer
    field :sessions, :integer
    field :sessions_done, :integer, default: 0
    field :status, Ecto.Enum, values: @statuses, default: :pending
    field :focus, :string
    field :exercise, :string
    field :content_source, Ecto.Enum, values: [:engine, :advisor], default: :engine
    field :last_session_at, :utc_datetime
    field :completed_at, :utc_datetime

    belongs_to :profile, Profile

    timestamps(type: :utc_datetime)
  end

  @type status :: :pending | :in_progress | :done | :skipped
  @type t :: %__MODULE__{}

  @planned_fields [
    :skill_id,
    :position,
    :kind,
    :reason,
    :target_level,
    :current_level,
    :transfer_from,
    :estimate_minutes,
    :sessions
  ]

  @doc "Changeset for the planned part of a step (from `Levelup.Planning.Path`)."
  @spec plan_changeset(t(), map()) :: Ecto.Changeset.t()
  def plan_changeset(step, attrs) do
    step
    |> cast(attrs, @planned_fields ++ [:focus, :exercise])
    |> validate_required(@planned_fields -- [:current_level, :transfer_from])
    |> validate_number(:sessions, greater_than: 0)
    |> clamp_sessions_done()
    |> unique_constraint([:profile_id, :skill_id])
  end

  @doc "Changeset for advisor-written focus and exercise."
  @spec content_changeset(t(), map()) :: Ecto.Changeset.t()
  def content_changeset(step, attrs) do
    step
    |> cast(attrs, [:focus, :exercise, :content_source])
    |> validate_length(:focus, max: 600)
    |> validate_length(:exercise, max: 600)
  end

  @doc """
  Records one finished session. The last session completes the step.
  """
  @spec log_session_changeset(t(), DateTime.t()) :: Ecto.Changeset.t()
  def log_session_changeset(%__MODULE__{sessions_done: done, sessions: total} = step, now)
      when done + 1 >= total do
    change(step, sessions_done: total, status: :done, last_session_at: now, completed_at: now)
  end

  def log_session_changeset(%__MODULE__{sessions_done: done} = step, now) do
    change(step, sessions_done: done + 1, status: :in_progress, last_session_at: now)
  end

  @doc "Marks the step done in one go."
  @spec complete_changeset(t(), DateTime.t()) :: Ecto.Changeset.t()
  def complete_changeset(%__MODULE__{sessions: total} = step, now) do
    change(step, status: :done, sessions_done: total, completed_at: now, last_session_at: now)
  end

  @doc "Skips the step (the learner decided they don't need it)."
  @spec skip_changeset(t(), DateTime.t()) :: Ecto.Changeset.t()
  def skip_changeset(step, now), do: change(step, status: :skipped, completed_at: now)

  @doc "Sends a done or skipped step back to the path."
  @spec reopen_changeset(t()) :: Ecto.Changeset.t()
  def reopen_changeset(%__MODULE__{sessions_done: 0} = step),
    do: change(step, status: :pending, completed_at: nil)

  def reopen_changeset(%__MODULE__{sessions_done: done, sessions: total} = step) do
    change(step, status: :in_progress, sessions_done: min(done, total - 1), completed_at: nil)
  end

  @doc "True for steps that still need work."
  @spec open?(t()) :: boolean()
  def open?(%__MODULE__{status: status}), do: status in [:pending, :in_progress]

  @doc "Sessions still to do (0 for closed steps)."
  @spec sessions_left(t()) :: non_neg_integer()
  def sessions_left(%__MODULE__{status: status, sessions: total, sessions_done: done})
      when status in [:pending, :in_progress],
      do: max(total - done, 0)

  def sessions_left(%__MODULE__{}), do: 0

  # When a replan shrinks a step, keep the progress inside the new size.
  defp clamp_sessions_done(changeset) do
    sessions = get_field(changeset, :sessions)
    done = get_field(changeset, :sessions_done) || 0

    if sessions && done > sessions - 1 and get_field(changeset, :status) != :done,
      do: put_change(changeset, :sessions_done, max(sessions - 1, 0)),
      else: changeset
  end
end
