defmodule Levelup.Advisor.Review do
  @moduledoc """
  The advisor's take on a path: a summary, per-step notes and skip hints.

  `source` says who wrote it: `:llm` (the model, validated) or `:engine`
  (the deterministic fallback).
  """

  @enforce_keys [:summary, :notes, :skips, :source]
  defstruct [:summary, :notes, :skips, :source, dropped: 0]

  @type t :: %__MODULE__{
          summary: String.t(),
          notes: %{pos_integer() => %{focus: String.t(), exercise: String.t()}},
          skips: [%{skill_id: pos_integer(), reason: String.t()}],
          source: :llm | :engine,
          dropped: non_neg_integer()
        }
end
