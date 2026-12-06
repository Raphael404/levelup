defmodule Levelup.LLM do
  @moduledoc """
  The contract every LLM provider implements, and the shared types.

  Nothing outside `Levelup.LLM.Gateway` calls a provider directly: the
  gateway adds timeouts, retries, a circuit breaker and fault injection, and
  picks the provider from the selected model (`Levelup.LLM.Models`).

  Providers: `Levelup.LLM.Anthropic` (Claude) and `Levelup.LLM.OpenAI`
  (ChatGPT, or any OpenAI-compatible server such as Ollama). Tests use
  `Levelup.LLM.Mock` (Mox), so the suite never touches the network.
  """

  defmodule Request do
    @moduledoc "A provider-neutral chat request."

    @enforce_keys [:system, :messages]
    defstruct [:system, :messages, max_tokens: 1_500]

    @type message :: %{role: :user | :assistant, content: String.t()}
    @type t :: %__MODULE__{system: String.t(), messages: [message()], max_tokens: pos_integer()}
  end

  @typedoc """
  Why a call failed. Transient errors (`:timeout`, `{:http, 429}`,
  `{:http, 5xx}`, `{:transport, _}`) are retried by the gateway.
  """
  @type error ::
          :timeout
          | :no_api_key
          | :circuit_open
          | :empty_response
          | :truncated
          | {:http, pos_integer()}
          | {:transport, term()}
          | {:crashed, term()}

  @doc "Sends a request to the model named in `opts[:model]` and returns its text."
  @callback complete(Request.t(), keyword()) :: {:ok, String.t()} | {:error, error()}

  @doc "True when the provider is configured (for example, an API key is set)."
  @callback configured?() :: boolean()

  @doc "Reads a key from `config :levelup, Levelup.LLM`."
  @spec config(atom(), term()) :: term()
  def config(key, default \\ nil) do
    :levelup
    |> Application.get_env(__MODULE__, [])
    |> Keyword.get(key, default)
  end

  @doc """
  A safe hint at the API key a provider is using: its first characters and
  last four, so it can be matched against the provider's console without
  showing the secret. `nil` when no key is set.

      iex> Levelup.LLM.fingerprint("sk-ant-api03-abcdefghijklmnopWXYZ")
      "sk-ant-…WXYZ"
      iex> Levelup.LLM.fingerprint(nil)
      nil
  """
  @spec fingerprint(String.t() | nil) :: String.t() | nil
  def fingerprint(key) when is_binary(key) and byte_size(key) >= 12,
    do: String.slice(key, 0, 7) <> "…" <> String.slice(key, -4, 4)

  def fingerprint(key) when is_binary(key) and key != "", do: "set (too short to be a key)"
  def fingerprint(_key), do: nil

  @doc "Fingerprint of the configured key for a provider (`:anthropic`, `:openai`)."
  @spec key_fingerprint(atom()) :: String.t() | nil
  def key_fingerprint(:anthropic), do: fingerprint(config(:anthropic_api_key))
  def key_fingerprint(:openai), do: fingerprint(config(:openai_api_key))
  def key_fingerprint(_provider), do: nil

  @doc """
  True for errors worth retrying.

      iex> Levelup.LLM.transient?(:timeout)
      true
      iex> Levelup.LLM.transient?({:http, 503})
      true
      iex> Levelup.LLM.transient?({:http, 401})
      false
  """
  @spec transient?(error()) :: boolean()
  def transient?(:timeout), do: true
  def transient?({:http, 429}), do: true
  def transient?({:http, status}) when status >= 500, do: true
  def transient?({:transport, _reason}), do: true
  def transient?(_error), do: false

  @doc "A short human explanation of an error, safe to show in the UI."
  @spec describe(error() | atom()) :: String.t()
  def describe(:timeout), do: "the model took too long to answer"
  def describe(:no_api_key), do: "no API key is configured"

  def describe(:circuit_open),
    do: "the model failed several times, so calls are paused for a moment"

  def describe(:empty_response), do: "the model returned an empty answer"
  def describe(:truncated), do: "the model's answer was cut off before it finished"
  def describe(:invalid_output), do: "the model's answer didn't match the expected format"
  def describe({:http, 429}), do: "the model is rate limited"

  def describe({:http, status}) when status >= 500,
    do: "the model service had an error (#{status})"

  def describe({:http, status}) when status in [401, 403],
    do: "the API key was rejected (#{status})"

  def describe({:http, status}), do: "the model rejected the request (#{status})"
  def describe({:transport, _}), do: "the model couldn't be reached"
  def describe({:crashed, _}), do: "the request crashed"
  def describe(_other), do: "something went wrong"
end
