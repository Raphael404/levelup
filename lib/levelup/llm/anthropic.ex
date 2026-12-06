defmodule Levelup.LLM.Anthropic do
  @moduledoc """
  `Levelup.LLM` provider for Anthropic's Messages API, using Req.

  Configured in `config/runtime.exs` from environment variables:

    * `ANTHROPIC_API_KEY` - required for Claude models

  The model comes from the gateway (`opts[:model]`).

  Retries are off here on purpose: the gateway owns retry policy, so
  attempts, backoff and the circuit breaker see every failure.
  """

  @behaviour Levelup.LLM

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
      headers: [{"x-api-key", api_key()}, {"anthropic-version", @api_version}],
      receive_timeout: Keyword.get(opts, :timeout, 20_000),
      retry: false
    ]
    |> Keyword.merge(LLM.config(:anthropic_req_options, []))
    |> Req.new()
    |> Req.post()
  end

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
  defp handle_response({:ok, %Req.Response{status: status}}), do: {:error, {:http, status}}
  defp handle_response({:error, %Req.TransportError{reason: :timeout}}), do: {:error, :timeout}

  defp handle_response({:error, %Req.TransportError{reason: reason}}),
    do: {:error, {:transport, reason}}

  defp handle_response({:error, exception}),
    do: {:error, {:transport, Exception.message(exception)}}

  defp api_key, do: LLM.config(:anthropic_api_key)
end
