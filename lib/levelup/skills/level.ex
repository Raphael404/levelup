defmodule Levelup.Skills.Level do
  @moduledoc """
  Proficiency levels, ordered from `:beginner` to `:expert`.

  Used for what a user knows and for what a goal requires.
  """

  @levels [:beginner, :intermediate, :advanced, :expert]

  @type t :: :beginner | :intermediate | :advanced | :expert

  @doc "All levels, lowest first."
  @spec all() :: [t()]
  def all, do: @levels

  @doc """
  Numeric rank of a level, 1 (beginner) to 4 (expert).

      iex> Levelup.Skills.Level.rank(:advanced)
      3
  """
  @spec rank(t()) :: 1..4
  def rank(:beginner), do: 1
  def rank(:intermediate), do: 2
  def rank(:advanced), do: 3
  def rank(:expert), do: 4

  @doc """
  True when `level` reaches `required`.

      iex> Levelup.Skills.Level.meets?(:advanced, :intermediate)
      true
      iex> Levelup.Skills.Level.meets?(:beginner, :intermediate)
      false
  """
  @spec meets?(t(), t()) :: boolean()
  def meets?(level, required), do: rank(level) >= rank(required)

  @doc """
  Parses a level from a string or atom, as found in JSON or form params.

      iex> Levelup.Skills.Level.cast("expert")
      {:ok, :expert}
      iex> Levelup.Skills.Level.cast("guru")
      :error
  """
  @spec cast(term()) :: {:ok, t()} | :error
  def cast(level) when level in @levels, do: {:ok, level}

  def cast(level) when is_binary(level) do
    Enum.find_value(@levels, :error, fn known ->
      if Atom.to_string(known) == level, do: {:ok, known}
    end)
  end

  def cast(_), do: :error

  @doc "Human label for a level."
  @spec label(t()) :: String.t()
  def label(level), do: level |> Atom.to_string() |> String.capitalize()
end
