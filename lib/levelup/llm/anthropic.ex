defmodule Levelup.LLM.Anthropic do
  @moduledoc """
  `Levelup.LLM` provider for Anthropic's Messages API, using Req.

  Configured in `config/runtime.exs` from environment variables:

    * `ANTHROPIC_API_KEY` - required for Claude models
    * `ANTHROPIC_WORKSPACE_ID` - only for keys that aren't scoped to a
      workspace (for example keys linked to a user); sent as the
      `anthropic-workspace-id` header

  The model comes from the gateway (`opts[:model]`).

  Retries are off here on purpose: the gateway owns retry policy, so
  attempts, backoff and the circuit breaker see every failure.
  """

  @behaviour Levelup.LLM

  require Logger

  alias Levelup.LLM
  alias Levelup.LLM.Request

  @url "https://api.anthropic.com/v1/messages"
  @api_version "2023-06-01"

  @impl LLM
  def configured?, do: api_key() not in [nil, ""]

  @impl LLM
  def complete(%Request{} = request, opts \\ []) do
    if configured?() do
      request
      |> post(opts)
      |> handle_response()
    else
      {:error, :no_api_key}
    end
  end

  defp post(request, opts) do
    [
      url: @url,
      json: %{
        model: Keyword.get(opts, :model, "claude-haiku-5-5"),
        max_tokens: request.max_tokens,
        system: request.system,
        messages: Enum.map(request.messages, &%{role: &1.role, content: &1.content})
      },
      headers: headers(),
      receive_timeout: Keyword.get(opts, :timeout, 20_000),
      retry: false
    ]
    |> Keyword.merge(LLM.config(:anthropic_req_options, []))
    |> Req.new()
    |> Req.post()
  end

  # Hitting max_tokens leaves half a JSON object: say so instead of letting
  # the parser report a format error.
  defp handle_response({:ok, %Req.Response{status: 200, body: %{"stop_reason" => "max_tokens"}}}),
    do: {:error, :truncated}

  defp handle_response({:ok, %Req.Response{status: 200, body: %{"content" => content}}}) do
    content
    |> Enum.filter(&match?(%{"type" => "text"}, &1))
    |> Enum.map_join("", & &1["text"])
    |> case do
      "" -> {:error, :empty_response}
      text -> {:ok, text}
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

  defp headers do
    workspace =
      case LLM.config(:anthropic_workspace_id) do
        id when is_binary(id) and id != "" -> [{"anthropic-workspace-id", id}]
        _none -> []
      end

    # The key goes in the Authorization header as a bearer token, the form the
    # docs give first; it works for every key type, including keys linked to a
    # user. (x-api-key is the legacy alternative.)
    [{"authorization", "Bearer " <> api_key()}, {"anthropic-version", @api_version}] ++ workspace
  end

  # The provider's own explanation (never the key) helps tell a wrong key
  # from a missing workspace or an empty balance.
  defp log_rejection(status, %{"error" => %{"message" => message}}),
    do: Logger.warning("Anthropic returned #{status}: #{message}")

  defp log_rejection(_status, _body), do: :ok

  defp api_key, do: LLM.config(:anthropic_api_key)
end
