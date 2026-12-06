defmodule Levelup.Profiles do
  @moduledoc """
  Skill profiles: what a learner knows, their goal and their daily time.
  """

  import Ecto.Query, warn: false

  alias Levelup.Profiles.{GapAdjustment, Profile, Target}
  alias Levelup.Repo
  alias Levelup.Skills
  alias Levelup.Skills.Goal

  @preloads [:skills, :gap_adjustments]

  @doc "Lists profiles, newest first."
  @spec list_profiles() :: [Profile.t()]
  def list_profiles do
    Profile
    |> order_by(desc: :inserted_at, desc: :id)
    |> preload(^@preloads)
    |> Repo.all()
  end

  @doc "Gets a profile with its skills and gap adjustments. Raises if missing."
  @spec get_profile!(integer() | String.t()) :: Profile.t()
  def get_profile!(id), do: Profile |> preload(^@preloads) |> Repo.get!(id)

  @doc "Creates a profile."
  @spec create_profile(map()) :: {:ok, Profile.t()} | {:error, Ecto.Changeset.t()}
  def create_profile(attrs) do
    %Profile{skills: [], gap_adjustments: []}
    |> Profile.changeset(attrs)
    |> Repo.insert()
    |> preload_result()
  end

  @doc "Updates a profile (name, goal, daily minutes, skills)."
  @spec update_profile(Profile.t(), map()) :: {:ok, Profile.t()} | {:error, Ecto.Changeset.t()}
  def update_profile(%Profile{} = profile, attrs) do
    profile
    |> Profile.changeset(attrs)
    |> Repo.update()
    |> preload_result()
  end

  @doc "Deletes a profile and everything attached to it."
  @spec delete_profile(Profile.t()) :: {:ok, Profile.t()} | {:error, Ecto.Changeset.t()}
  def delete_profile(%Profile{} = profile), do: Repo.delete(profile)

  @doc "A changeset for tracking profile form changes."
  @spec change_profile(Profile.t(), map()) :: Ecto.Changeset.t()
  def change_profile(%Profile{} = profile, attrs \\ %{}), do: Profile.changeset(profile, attrs)

  @doc """
  Sets a free-text goal and the skill targets it was mapped to.
  """
  @spec set_custom_goal(Profile.t(), String.t(), [Goal.Target.t()]) ::
          {:ok, Profile.t()} | {:error, Ecto.Changeset.t()}
  def set_custom_goal(%Profile{} = profile, text, targets) do
    embeds = Enum.map(targets, &%Target{skill_id: &1.skill_id, level: &1.level})

    profile
    |> Profile.custom_goal_changeset(text, embeds)
    |> Repo.update()
    |> preload_result()
  end

  @doc """
  Resolves the profile's goal into a `Levelup.Skills.Goal`.
  """
  @spec goal(Profile.t()) :: {:ok, Goal.t()} | :error
  def goal(%Profile{goal_kind: :custom, goal_text: text, custom_targets: targets})
      when targets != [] do
    {:ok,
     Goal.custom(text, Enum.map(targets, &%Goal.Target{skill_id: &1.skill_id, level: &1.level}))}
  end

  def goal(%Profile{goal_kind: :stack, goal_ref: ref}) do
    case Integer.parse(ref || "") do
      {id, ""} -> Skills.fetch_goal({:stack, id})
      _ -> :error
    end
  end

  def goal(%Profile{goal_kind: kind, goal_ref: ref}) when kind in [:role, :project],
    do: Skills.fetch_goal({kind, ref})

  def goal(%Profile{}), do: :error

  @doc """
  What the learner knows, as `%{skill_id => level}`.
  """
  @spec known_levels(Profile.t()) :: %{Levelup.Skills.Skill.id() => Levelup.Skills.Level.t()}
  def known_levels(%Profile{skills: skills}), do: Map.new(skills, &{&1.skill_id, &1.level})

  @doc """
  Manual gap changes, as `%{add: [skill_id], remove: [skill_id]}`.
  """
  @spec adjustments(Profile.t()) :: %{add: [integer()], remove: [integer()]}
  def adjustments(%Profile{gap_adjustments: adjustments}) do
    grouped = Enum.group_by(adjustments, & &1.action, & &1.skill_id)
    %{add: Map.get(grouped, :add, []), remove: Map.get(grouped, :remove, [])}
  end

  @doc """
  Adds a skill to the gap (`:add`) or removes it (`:remove`). Replaces any
  earlier adjustment for the same skill.
  """
  @spec adjust_gap(Profile.t(), integer(), :add | :remove) ::
          {:ok, Profile.t()} | {:error, Ecto.Changeset.t()}
  def adjust_gap(%Profile{id: profile_id} = profile, skill_id, action)
      when action in [:add, :remove] do
    %GapAdjustment{profile_id: profile_id}
    |> GapAdjustment.changeset(%{skill_id: skill_id, action: action})
    |> Repo.insert(
      on_conflict: {:replace, [:action, :updated_at]},
      conflict_target: [:profile_id, :skill_id]
    )
    |> case do
      {:ok, _adjustment} -> {:ok, get_profile!(profile.id)}
      {:error, _} = error -> error
    end
  end

  @doc "Removes the manual adjustment for a skill, if any."
  @spec reset_gap_adjustment(Profile.t(), integer()) :: {:ok, Profile.t()}
  def reset_gap_adjustment(%Profile{id: profile_id}, skill_id) do
    GapAdjustment
    |> where(profile_id: ^profile_id, skill_id: ^skill_id)
    |> Repo.delete_all()

    {:ok, get_profile!(profile_id)}
  end

  defp preload_result({:ok, profile}), do: {:ok, Repo.preload(profile, @preloads, force: true)}
  defp preload_result(error), do: error
end
