defmodule Levelup.Export do
  @moduledoc """
  Exports a profile's path as Markdown, to keep in a repo or a notes app.
  """

  alias Levelup.Planning
  alias Levelup.Planning.Step
  alias Levelup.Profiles
  alias Levelup.Profiles.Profile
  alias Levelup.Skills

  @doc "The profile's goal, progress and path as a Markdown document."
  @spec markdown(Profile.t()) :: String.t()
  def markdown(%Profile{} = profile) do
    steps = Planning.list_steps(profile)
    progress = Planning.progress(steps, profile.daily_minutes)

    goal =
      case Profiles.goal(profile) do
        {:ok, goal} -> goal.name
        :error -> "No goal yet"
      end

    """
    # #{profile.name}

    Goal: **#{goal}**. #{progress.percent}% done, #{progress.sessions_left} sessions of #{profile.daily_minutes} minutes left.

    #{Enum.map_join(Enum.with_index(steps, 1), "\n", &step_markdown/1)}
    """
  end

  defp step_markdown({%Step{} = step, index}) do
    box = if Step.open?(step), do: " ", else: "x"

    """
    - [#{box}] **#{index}. #{Skills.skill_name(step.skill_id)}** (#{step.sessions_done}/#{step.sessions} sessions)
      #{step.focus}
      Exercise: #{step.exercise}
    """
  end
end
