defmodule Levelup.LLM.OpenAITest do
  # Changes application env, so not async.
  use ExUnit.Case, async: false

  alias Levelup.LLM.{OpenAI, Request}

  @request %Request{
    system: "Be brief.",
    messages: [%{role: :user, content: "Hi"}],
    max_tokens: 50
  }

  setup do
    original = Application.get_env(:levelup, Levelup.LLM)
    on_exit(fn -> Application.put_env(:levelup, Levelup.LLM, original) end)

    put_config(
      openai_api_key: "test-key",
      openai_base_url: nil,
      openai_req_options: [plug: {Req.Test, OpenAI}]
    )

    :ok
  end

  defp put_config(changes) do
    Application.put_env(
      :levelup,
      Levelup.LLM,
      Keyword.merge(Application.get_env(:levelup, Levelup.LLM), changes)
    )
  end

  defp decoded_body(conn) do
    {:ok, body, conn} = Plug.Conn.read_body(conn)
    {Jason.decode!(body), conn}
  end

  test "sends a chat completion with the system prompt first" do
    Req.Test.stub(OpenAI, fn conn ->
      assert conn.request_path == "/v1/chat/completions"
      assert ["Bearer test-key"] = Plug.Conn.get_req_header(conn, "authorization")
      {body, conn} = decoded_body(conn)

      assert %{
               "model" => "gpt-4.1-mini",
               "max_completion_tokens" => 50,
               "messages" => [
                 %{"role" => "system", "content" => "Be brief."},
                 %{"role" => "user", "content" => "Hi"}
               ]
             } = body

      Req.Test.json(conn, %{"choices" => [%{"message" => %{"content" => "Hello"}}]})
    end)

    assert {:ok, "Hello"} = OpenAI.complete(@request, model: "gpt-4.1-mini")
  end

  test "gives reasoning models more room and low effort" do
    Req.Test.stub(OpenAI, fn conn ->
      {body, conn} = decoded_body(conn)
      assert %{"max_completion_tokens" => 200, "reasoning_effort" => "low"} = body
      Req.Test.json(conn, %{"choices" => [%{"message" => %{"content" => "ok"}}]})
    end)

    assert {:ok, "ok"} = OpenAI.complete(@request, model: "gpt-5-mini")
  end

  test "talks to an OpenAI-compatible server without a key" do
    put_config(openai_api_key: nil, openai_base_url: "http://localhost:11434/v1/")

    Req.Test.stub(OpenAI, fn conn ->
      assert conn.host == "localhost"
      assert conn.request_path == "/v1/chat/completions"
      assert [] = Plug.Conn.get_req_header(conn, "authorization")
      {body, conn} = decoded_body(conn)
      assert %{"max_tokens" => 50} = body
      Req.Test.json(conn, %{"choices" => [%{"message" => %{"content" => "local"}}]})
    end)

    assert OpenAI.configured?()
    assert {:ok, "local"} = OpenAI.complete(@request, model: "llama3.2")
  end

  test "maps errors" do
    Req.Test.stub(
      OpenAI,
      &(&1 |> Plug.Conn.put_status(429) |> Req.Test.json(%{"error" => "slow down"}))
    )

    assert {:error, {:http, 429}} = OpenAI.complete(@request)

    Req.Test.stub(OpenAI, &Req.Test.transport_error(&1, :timeout))
    assert {:error, :timeout} = OpenAI.complete(@request)

    Req.Test.stub(
      OpenAI,
      &Req.Test.json(&1, %{"choices" => [%{"message" => %{"content" => nil}}]})
    )

    assert {:error, :empty_response} = OpenAI.complete(@request)
  end

  test "reports an answer cut off by the token limit" do
    Req.Test.stub(
      OpenAI,
      &Req.Test.json(&1, %{
        "choices" => [
          %{"message" => %{"content" => ~s({"summary": "Half)}, "finish_reason" => "length"}
        ]
      })
    )

    assert {:error, :truncated} = OpenAI.complete(@request)
  end

  test "refuses to call without a key or base URL" do
    put_config(openai_api_key: nil, openai_base_url: nil)

    refute OpenAI.configured?()
    assert {:error, :no_api_key} = OpenAI.complete(@request)
  end
end
