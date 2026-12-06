defmodule Levelup.Planning.Content do
  @moduledoc """
  Deterministic focus and exercise text for a step.

  This is what every step shows when the advisor is off, unavailable or has
  not reviewed the path yet. The advisor replaces it with tailored text.
  """

  alias Levelup.Planning.Path.Entry
  alias Levelup.Skills
  alias Levelup.Skills.Level

  @doc "Focus and exercise for a planned entry."
  @spec for_entry(Entry.t()) :: %{focus: String.t(), exercise: String.t()}
  def for_entry(%Entry{} = entry) do
    name = Skills.skill_name(entry.skill_id)
    %{focus: focus(entry, name), exercise: exercise(entry, name)}
  end

  defp focus(%Entry{transfer_from: from} = entry, name) when is_integer(from) do
    known = Skills.skill_name(from)

    "You already know #{known}. Map what carries over to #{name} first, then spend " <>
      "your time on what is different. Aim for #{level(entry)}."
  end

  defp focus(%Entry{reason: :prerequisite} = entry, name) do
    "Foundation for what comes next. Learn the core ideas of #{name}, enough to read " <>
      "and change existing code. Aim for #{level(entry)}."
  end

  defp focus(%Entry{kind: :level_up, current_level: current} = entry, name) do
    "You use #{name} at #{current |> Level.label() |> String.downcase()} level. " <>
      "Go deeper: the parts you have been avoiding, and how experts structure it. " <>
      "Aim for #{level(entry)}."
  end

  defp focus(entry, name) do
    "Learn #{name} from the ground up: core concepts, the standard tooling and the " <>
      "idiomatic way to structure a small project. Aim for #{level(entry)}."
  end

  defp exercise(%Entry{kind: :level_up}, name),
    do: "Take something you built with #{name} and rewrite one part the way an expert would."

  defp exercise(%Entry{reason: :prerequisite}, name),
    do: "Write a small script or page in #{name} without copying from a tutorial."

  defp exercise(_entry, name),
    do: "Build a tiny project in #{name} and explain its structure to someone in five sentences."

  defp level(%Entry{target_level: level}), do: level |> Level.label() |> String.downcase()
end
