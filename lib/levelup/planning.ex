defmodule Levelup.Planning do
  @moduledoc """
  Gap analysis, learning paths and progress for a profile.

  The pure work happens in `Levelup.Planning.Gap` and `Levelup.Planning.Path`.
  This context loads their inputs, stores the result and tells subscribers
  (open LiveViews) when a path changes.

  ## Replanning

  `replan/3` rebuilds the path after anything changes (goal, known skills,
  gap adjustments, daily time, or an advisor reorder):

    * steps that are done or skipped stay as history, in place at the top
    * open steps that are still needed keep their progress and position
      preference; their estimate follows the new gap
    * open steps that are no longer needed are removed
    * a `Levelup.Planning.Revision` records what was added, removed or
      moved, and why
  """

  import Ecto.Query, warn: false

  alias Ecto.Multi
  alias Levelup.Planning.{Content, Gap, Path, Revision, Step}
  alias Levelup.Profiles
  alias Levelup.Profiles.Profile
  alias Levelup.Repo
  alias Levelup.Skills

  defmodule Progress do
    @moduledoc "A summary of where a learner stands on their path."

    @enforce_keys [:done_steps, :total_steps, :percent, :sessions_left, :minutes_left]
    defstruct [
      :done_steps,
      :total_steps,
      :percent,
      :sessions_left,
      :minutes_left,
      :finish_on,
      :last_session_at,
      :days_idle
    ]

    @type t :: %__MODULE__{
            done_steps: non_neg_integer(),
            total_steps: non_neg_integer(),
            percent: 0..100,
            sessions_left: non_neg_integer(),
            minutes_left: non_neg_integer(),
            finish_on: Date.t() | nil,
            last_session_at: DateTime.t() | nil,
            days_idle: non_neg_integer() | nil
          }
  end

  ## Gap

  @doc """
  Runs the gap analysis for a profile.
  """
  @spec gap(Profile.t()) :: {:ok, Gap.t()} | {:error, :no_goal}
  def gap(%Profile{} = profile) do
    case Profiles.goal(profile) do
      {:ok, goal} ->
        {:ok,
         Gap.analyse(
           Skills.graph(),
           goal,
           Profiles.known_levels(profile),
           Profiles.adjustments(profile)
         )}

      :error ->
        {:error, :no_goal}
    end
  end

  ## Path

  @doc "Steps of a profile's path, in order."
  @spec list_steps(Profile.t()) :: [Step.t()]
  def list_steps(%Profile{id: profile_id}) do
    Step
    |> where(profile_id: ^profile_id)
    |> order_by(asc: :position)
    |> Repo.all()
  end

  @doc "Gets a step of a profile. Raises if it isn't there."
  @spec get_step!(Profile.t(), integer()) :: Step.t()
  def get_step!(%Profile{id: profile_id}, step_id),
    do: Repo.get_by!(Step, id: step_id, profile_id: profile_id)

  @doc "Path revisions, newest first."
  @spec list_revisions(Profile.t()) :: [Revision.t()]
  def list_revisions(%Profile{id: profile_id}) do
    Revision
    |> where(profile_id: ^profile_id)
    |> order_by(desc: :number)
    |> Repo.all()
  end

  @doc """
  Builds or rebuilds the path and records what changed.

  Options:

    * `:order` - preferred order of skill ids (from the advisor). Prerequisites
      still win: see `Levelup.Planning.Path.order/3`.

  Returns the new steps, the revision (`nil` when nothing changed) and the diff.
  """
  @spec replan(Profile.t(), String.t(), keyword()) ::
          {:ok, %{steps: [Step.t()], revision: Revision.t() | nil, diff: map()}}
          | {:error, :no_goal | Ecto.Changeset.t()}
  def replan(%Profile{} = profile, reason, opts \\ []) do
    with {:ok, gap} <- gap(profile) do
      existing = list_steps(profile)
      {history, open} = Enum.split_with(existing, &(not Step.open?(&1)))
      history_ids = MapSet.new(history, & &1.skill_id)
      open_ids = Enum.map(open, & &1.skill_id)

      entries =
        Skills.graph()
        |> Path.build(gap,
          daily_minutes: profile.daily_minutes,
          order: Keyword.get(opts, :order, open_ids ++ Gap.skill_ids(gap))
        )
        |> Enum.reject(&MapSet.member?(history_ids, &1.skill_id))

      diff = Path.diff(open_ids, Enum.map(entries, & &1.skill_id))
      record? = existing == [] or not Path.unchanged?(diff)

      profile
      |> replan_multi(history, open, entries)
      |> maybe_record_revision(profile, reason, diff, record?)
      |> Repo.transaction()
      |> case do
        {:ok, changes} ->
          steps = list_steps(profile)
          broadcast(profile, {:path_updated, profile.id})
          {:ok, %{steps: steps, revision: Map.get(changes, :revision), diff: diff}}

        {:error, _op, changeset, _changes} ->
          {:error, changeset}
      end
    end
  end

  @doc """
  The path, building it first if the profile has none yet.
  """
  @spec ensure_path(Profile.t()) :: {:ok, [Step.t()]} | {:error, :no_goal | Ecto.Changeset.t()}
  def ensure_path(%Profile{} = profile) do
    case list_steps(profile) do
      [] -> with {:ok, %{steps: steps}} <- replan(profile, "First path"), do: {:ok, steps}
      steps -> {:ok, steps}
    end
  end

  defp replan_multi(profile, history, open, entries) do
    open_by_skill = Map.new(open, &{&1.skill_id, &1})
    needed = MapSet.new(entries, & &1.skill_id)

    multi =
      open
      |> Enum.reject(&MapSet.member?(needed, &1.skill_id))
      |> Enum.reduce(Multi.new(), fn step, multi ->
        Multi.delete(multi, {:remove, step.id}, step)
      end)

    multi =
      history
      |> Enum.with_index(1)
      |> Enum.reduce(multi, fn {step, position}, multi ->
        Multi.update(multi, {:history, step.id}, Ecto.Changeset.change(step, position: position))
      end)

    entries
    |> Enum.with_index(length(history) + 1)
    |> Enum.reduce(multi, fn {entry, position}, multi ->
      changeset =
        entry_changeset(profile, Map.get(open_by_skill, entry.skill_id), entry, position)

      Multi.insert_or_update(multi, {:step, entry.skill_id}, changeset)
    end)
  end

  defp entry_changeset(profile, existing, entry, position) do
    attrs =
      entry
      |> Map.from_struct()
      |> Map.put(:position, position)
      |> Map.merge(content_for(existing, entry))

    Step.plan_changeset(existing || %Step{profile_id: profile.id}, attrs)
  end

  # Advisor-written content survives a replan; engine content is refreshed.
  defp content_for(%Step{content_source: :advisor}, _entry), do: %{}
  defp content_for(_step, entry), do: Content.for_entry(entry)

  defp maybe_record_revision(multi, _profile, _reason, _diff, false), do: multi

  defp maybe_record_revision(multi, profile, reason, diff, true) do
    Multi.insert(multi, :revision, fn _changes ->
      Revision.changeset(
        %Revision{profile_id: profile.id},
        Map.merge(diff, %{number: next_revision_number(profile), reason: reason})
      )
    end)
  end

  defp next_revision_number(%Profile{id: profile_id}) do
    Revision
    |> where(profile_id: ^profile_id)
    |> select([r], coalesce(max(r.number), 0))
    |> Repo.one()
    |> Kernel.+(1)
  end

  ## Progress

  @doc "Records a finished session; the last one completes the step."
  @spec log_session(Profile.t(), Step.t()) :: {:ok, Step.t()} | {:error, Ecto.Changeset.t()}
  def log_session(profile, %Step{} = step),
    do: step |> Step.log_session_changeset(now()) |> update_step(profile)

  @doc "Marks a step done."
  @spec complete_step(Profile.t(), Step.t()) :: {:ok, Step.t()} | {:error, Ecto.Changeset.t()}
  def complete_step(profile, %Step{} = step),
    do: step |> Step.complete_changeset(now()) |> update_step(profile)

  @doc "Skips a step."
  @spec skip_step(Profile.t(), Step.t()) :: {:ok, Step.t()} | {:error, Ecto.Changeset.t()}
  def skip_step(profile, %Step{} = step),
    do: step |> Step.skip_changeset(now()) |> update_step(profile)

  @doc "Puts a done or skipped step back on the path."
  @spec reopen_step(Profile.t(), Step.t()) :: {:ok, Step.t()} | {:error, Ecto.Changeset.t()}
  def reopen_step(profile, %Step{} = step),
    do: step |> Step.reopen_changeset() |> update_step(profile)

  @doc """
  Stores advisor-written focus and exercise text, keyed by skill id. Only
  open steps are touched.
  """
  @spec put_advisor_content(Profile.t(), %{
          integer() => %{focus: String.t(), exercise: String.t()}
        }) ::
          {:ok, [Step.t()]} | {:error, Ecto.Changeset.t()}
  def put_advisor_content(%Profile{} = profile, content_by_skill) do
    profile
    |> list_steps()
    |> Enum.filter(&(Step.open?(&1) and Map.has_key?(content_by_skill, &1.skill_id)))
    |> Enum.reduce(Multi.new(), fn step, multi ->
      attrs = content_by_skill |> Map.fetch!(step.skill_id) |> Map.put(:content_source, :advisor)
      Multi.update(multi, {:content, step.id}, Step.content_changeset(step, attrs))
    end)
    |> Repo.transaction()
    |> case do
      {:ok, _changes} ->
        broadcast(profile, {:path_updated, profile.id})
        {:ok, list_steps(profile)}

      {:error, _op, changeset, _changes} ->
        {:error, changeset}
    end
  end

  @doc """
  The step to work on now: the one in progress, else the first pending one.
  """
  @spec next_step([Step.t()]) :: Step.t() | nil
  def next_step(steps) do
    Enum.find(steps, &(&1.status == :in_progress)) || Enum.find(steps, &(&1.status == :pending))
  end

  @doc """
  Where the learner stands. One session a day is assumed, so a missed day
  moves the finish date instead of piling up work.
  """
  @spec progress([Step.t()], pos_integer(), DateTime.t()) :: Progress.t()
  def progress(steps, daily_minutes, now \\ DateTime.utc_now()) do
    total_sessions =
      steps |> Enum.reject(&(&1.status == :skipped)) |> Enum.map(& &1.sessions) |> Enum.sum()

    sessions_left = steps |> Enum.map(&Step.sessions_left/1) |> Enum.sum()

    last =
      steps
      |> Enum.map(& &1.last_session_at)
      |> Enum.reject(&is_nil/1)
      |> Enum.max(DateTime, fn -> nil end)

    %Progress{
      done_steps: Enum.count(steps, &(not Step.open?(&1))),
      total_steps: length(steps),
      percent: percent(total_sessions - sessions_left, total_sessions),
      sessions_left: sessions_left,
      minutes_left: sessions_left * daily_minutes,
      finish_on: if(sessions_left > 0, do: Date.add(DateTime.to_date(now), sessions_left)),
      last_session_at: last,
      days_idle: last && Date.diff(DateTime.to_date(now), DateTime.to_date(last))
    }
  end

  defp percent(_done, 0), do: 100
  defp percent(done, total), do: div(done * 100, total)

  ## PubSub

  @doc "Subscribes the caller to path changes of a profile."
  @spec subscribe(Profile.t() | integer()) :: :ok | {:error, term()}
  def subscribe(%Profile{id: id}), do: subscribe(id)
  def subscribe(profile_id), do: Phoenix.PubSub.subscribe(Levelup.PubSub, topic(profile_id))

  defp broadcast(%Profile{id: id}, message),
    do: Phoenix.PubSub.broadcast(Levelup.PubSub, topic(id), message)

  defp topic(profile_id), do: "profile:#{profile_id}:path"

  defp update_step(changeset, profile) do
    with {:ok, step} <- Repo.update(changeset) do
      broadcast(profile, {:path_updated, profile.id})
      {:ok, step}
    end
  end

  defp now, do: DateTime.utc_now(:second)
end
