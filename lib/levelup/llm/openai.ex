defmodule Levelup.LLM.OpenAI do
  @moduledoc """
  `Levelup.LLM` provider for OpenAI's Chat Completions API (ChatGPT models),
  using Req. It also works with any OpenAI-compatible server, such as Ollama,
  OpenRouter or Groq, through a base URL.

  Configured in `config/runtime.exs` from environment variables:

    * `OPENAI_API_KEY` - needed for api.openai.com
    * `OPENAI_BASE_URL` - optional, for example `http://localhost:11434/v1`
      for a local Ollama (no key needed)

  The model comes from the gateway (`opts[:model]`). Like the Anthropic
  provider, retries are off: the gateway owns retry policy.
  """

  @behaviour Levelup.LLM

  require Logger

  alias Levelup.LLM
  alias Levelup.LLM.Request

  @openai "https://api.openai.com/v1"

  @impl LLM
  def configured?, do: present?(api_key()) or custom_base_url?()

  @impl LLM
  def complete(%Request{} = request, opts \\ []) do
    if configured?() do
      request
      |> post(Keyword.get(opts, :model, "gpt-5-mini"), opts)
      |> handle_response()
    else
      {:error, :no_api_key}
    end
  end

  defp post(request, model, opts) do
    [
      url: base_url() <> "/chat/completions",
      json: body(request, model),
      headers: auth_headers(),
      receive_timeout: Keyword.get(opts, :timeout, 20_000),
      retry: false
    ]
    |> Keyword.merge(LLM.config(:openai_req_options, []))
    |> Req.new()
    |> Req.post()
  end

  defp body(request, model) do
    messages =
      [%{role: "system", content: request.system}] ++
        Enum.map(request.messages, &%{role: Atom.to_string(&1.role), content: &1.content})

    %{model: model, messages: messages}
    |> Map.merge(limits(model, request.max_tokens))
  end

  # OpenAI's reasoning models (gpt-5, o-series) take max_completion_tokens and
  # spend part of it on reasoning, so they get more room and low effort.
  # Other OpenAI-compatible servers expect the classic max_tokens.
  defp limits(model, max_tokens) do
    cond do
      custom_base_url?() -> %{max_tokens: max_tokens}
      reasoning_model?(model) -> %{max_completion_tokens: max_tokens * 4, reasoning_effort: "low"}
      true -> %{max_completion_tokens: max_tokens}
    end
  end

  defp reasoning_model?(model), do: String.starts_with?(model, ["gpt-5", "o1", "o3", "o4"])

  # "length" means the token limit cut the answer off mid-JSON.
  defp handle_response(
         {:ok,
          %Req.Response{status: 200, body: %{"choices" => [%{"finish_reason" => "length"} | _]}}}
       ),
       do: {:error, :truncated}

  defp handle_response({:ok, %Req.Response{status: 200, body: %{"choices" => [choice | _]}}}) do
    case get_in(choice, ["message", "content"]) do
      text when is_binary(text) and text != "" -> {:ok, text}
      _empty -> {:error, :empty_response}
    end
  end

  defp handle_response({:ok, %Req.Response{status: 200}}), do: {:error, :empty_response}

  defp handle_response({:ok, %Req.Response{status: status, body: body}}) do
    log_rejection(status, body)
    {:error, {:http, status}}
  end

  defp handle_response({:error, %Req.TransportError{reason: :timeout}}), do: {:error, :timeout}

  defp handle_response({:error, %Req.TransportError{reason: reason}}),
    do: {:error, {:transport, reason}}

  defp handle_response({:error, exception}),
    do: {:error, {:transport, Exception.message(exception)}}

  # The provider's own explanation (never the key) helps tell a wrong key
  # from a missing project, quota or model access.
  defp log_rejection(status, %{"error" => %{"message" => message}}),
    do: Logger.warning("OpenAI returned #{status}: #{message}")

  defp log_rejection(_status, _body), do: :ok

  defp auth_headers do
    if present?(api_key()), do: [{"authorization", "Bearer " <> api_key()}], else: []
  end

  defp base_url, do: (LLM.config(:openai_base_url) || @openai) |> String.trim_trailing("/")
  defp custom_base_url?, do: present?(LLM.config(:openai_base_url))
  defp api_key, do: LLM.config(:openai_api_key)
  defp present?(value), do: is_binary(value) and value != ""
end
