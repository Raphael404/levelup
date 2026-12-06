defmodule Levelup.LLM.Models do
  @moduledoc """
  The models the advisor can use, and which one is the default.

  The catalogue is configuration (`config :levelup, Levelup.LLM, models: ...`),
  a list of `{provider, model_id, label}`. Each provider maps to a module that
  implements `Levelup.LLM` (`providers: [anthropic: ..., openai: ...]`). A model
  is *available* when its provider is configured, for example when its API key
  is set. `LEVELUP_LLM_MODEL` can add a model that isn't in the list.
  """

  alias Levelup.LLM

  defmodule Model do
    @moduledoc "One model in the catalogue."
    @enforce_keys [:id, :provider, :label, :module]
    defstruct [:id, :provider, :label, :module]

    @type t :: %__MODULE__{id: String.t(), provider: atom(), label: String.t(), module: module()}
  end

  @doc "Every model in the catalogue, in configured order."
  @spec all() :: [Model.t()]
  def all do
    providers = LLM.config(:providers, [])

    :models
    |> LLM.config([])
    |> with_custom_model(providers)
    |> Enum.flat_map(fn {provider, id, label} ->
      case Keyword.fetch(providers, provider) do
        {:ok, module} -> [%Model{id: id, provider: provider, label: label, module: module}]
        :error -> []
      end
    end)
  end

  @doc "Looks up a model by id."
  @spec fetch(String.t()) :: {:ok, Model.t()} | :error
  def fetch(id) do
    Enum.find_value(all(), :error, fn
      %Model{id: ^id} = model -> {:ok, model}
      _model -> nil
    end)
  end

  @doc "True when the model's provider is configured."
  @spec available?(Model.t()) :: boolean()
  def available?(%Model{module: module}), do: module.configured?()

  @doc """
  The model to use when nobody picked one:

    1. `LEVELUP_LLM_MODEL` (`:default_model`) if set
    2. the first model of `LEVELUP_LLM_PROVIDER` (`:default_provider`) if set
    3. the first model whose provider is configured
    4. the first model in the catalogue
  """
  @spec default() :: Model.t()
  def default do
    models = all()

    with :error <- by_id(models, LLM.config(:default_model)),
         :error <- by_provider(models, LLM.config(:default_provider)),
         :error <- first_available(models) do
      hd(models)
    else
      {:ok, model} -> model
    end
  end

  @doc "Human name of a provider."
  @spec provider_label(atom()) :: String.t()
  def provider_label(:anthropic), do: "Anthropic"
  def provider_label(:openai), do: "OpenAI"
  def provider_label(other), do: other |> Atom.to_string() |> String.capitalize()

  @doc "The environment variable that configures a provider, for hints in the UI."
  @spec provider_env(atom()) :: String.t()
  def provider_env(:anthropic), do: "ANTHROPIC_API_KEY"
  def provider_env(:openai), do: "OPENAI_API_KEY"
  def provider_env(other), do: "#{other |> Atom.to_string() |> String.upcase()}_API_KEY"

  defp by_id(_models, nil), do: :error

  defp by_id(models, id) do
    Enum.find_value(models, :error, &(&1.id == id && {:ok, &1}))
  end

  defp by_provider(_models, nil), do: :error

  defp by_provider(models, provider) do
    Enum.find_value(models, :error, &(&1.provider == provider && {:ok, &1}))
  end

  defp first_available(models) do
    Enum.find_value(models, :error, &(available?(&1) && {:ok, &1}))
  end

  # A model named in LEVELUP_LLM_MODEL but missing from the list joins it,
  # under the default provider (or the first provider).
  defp with_custom_model(models, providers) do
    with id when is_binary(id) <- LLM.config(:default_model),
         false <- Enum.any?(models, fn {_provider, model_id, _label} -> model_id == id end),
         [{first, _module} | _] <- providers do
      models ++ [{LLM.config(:default_provider) || first, id, id}]
    else
      _ -> models
    end
  end
end
