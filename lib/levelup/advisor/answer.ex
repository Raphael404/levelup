defmodule Levelup.Advisor.Answer do
  @moduledoc """
  The advisor's answer to a question about the path order.

  `guard` reports what happened to a proposed reorder:

    * `:none` - no reorder proposed
    * `:valid` - the proposal keeps every prerequisite and can be applied
    * `{:rejected, why}` - the proposal was dropped, with a reason to show
  """

  @enforce_keys [:text, :guard, :source]
  defstruct [:text, :proposed_order, :guard, :source]

  @type t :: %__MODULE__{
          text: String.t(),
          proposed_order: [pos_integer()] | nil,
          guard: :none | :valid | {:rejected, String.t()},
          source: :llm | :engine
        }
end
