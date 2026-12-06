defmodule Levelup.Advisor.Output do
  @moduledoc """
  Turns model text into validated data.

  Models are asked for JSON but may wrap it in prose or a code fence, or
  answer with something else entirely. This module extracts the outermost
  JSON object, decodes it, and casts it with an embedded schema changeset.
  Anything that doesn't fit is `{:error, :invalid_output}`; the advisor then
  falls back to the deterministic engine.
  """

  require Logger

  @doc """
  Extracts the JSON object from `text` and casts it with `schema`'s
  `changeset/2`. Returns the applied struct, or `{:error, :invalid_output}`.
  """
  @spec parse(String.t(), module()) :: {:ok, struct()} | {:error, :invalid_output}
  def parse(text, schema) when is_binary(text) do
    with {:ok, json} <- extract_object(text),
         {:ok, map} when is_map(map) <- Jason.decode(json),
         %Ecto.Changeset{valid?: true} = changeset <- schema.changeset(struct(schema), map) do
      {:ok, Ecto.Changeset.apply_changes(changeset)}
    else
      rejected ->
        # Only the kind of problem is logged, never the model's text.
        Logger.warning("Advisor answer rejected: #{why(rejected)}")
        {:error, :invalid_output}
    end
  end

  defp why(:error), do: "no JSON object in the answer"
  defp why({:error, %Jason.DecodeError{}}), do: "the JSON doesn't parse (cut off?)"
  defp why({:ok, _not_a_map}), do: "the JSON is not an object"

  defp why(%Ecto.Changeset{} = changeset),
    do: "invalid fields #{inspect(Map.keys(errors(changeset)))}"

  defp errors(changeset), do: Ecto.Changeset.traverse_errors(changeset, fn {msg, _} -> msg end)

  defp extract_object(text) do
    with {start, _} <- :binary.match(text, "{"),
         [_ | _] = ends <- :binary.matches(text, "}"),
         {stop, _} = List.last(ends),
         true <- stop > start do
      {:ok, binary_part(text, start, stop - start + 1)}
    else
      _ -> :error
    end
  end
end
