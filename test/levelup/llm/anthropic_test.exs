defmodule Levelup.LLM.AnthropicTest do
  # Changes application env, so not async.
  use ExUnit.Case, async: false

  alias Levelup.LLM.{Anthropic, Request}

  doctest Levelup.LLM

  @request %Request{
    system: "Be brief.",
    messages: [%{role: :user, content: "Hi"}],
    max_tokens: 50
  }

  setup do
    original = Application.get_env(:levelup, Levelup.LLM)

    Application.put_env(
      :levelup,
      Levelup.LLM,
      Keyword.merge(original,
        anthropic_api_key: "test-key",
        anthropic_req_options: [plug: {Req.Test, Anthropic}]
      )
    )

    on_exit(fn -> Application.put_env(:levelup, Levelup.LLM, original) end)
  end

  test "sends a Messages API request and joins the text blocks" do
    Req.Test.stub(Anthropic, fn conn ->
      assert ["Bearer test-key"] = Plug.Conn.get_req_header(conn, "authorization")
      {:ok, body, conn} = Plug.Conn.read_body(conn)

      assert %{"system" => "Be brief.", "max_tokens" => 50, "messages" => [%{"role" => "user"}]} =
               Jason.decode!(body)

      Req.Test.json(conn, %{
        "content" => [%{"type" => "text", "text" => "Hel"}, %{"type" => "text", "text" => "lo"}]
      })
    end)

    assert {:ok, "Hello"} = Anthropic.complete(@request, model: "claude-sonnet-5-5")
  end

  test "sends the workspace header when one is configured" do
    Application.put_env(
      :levelup,
      Levelup.LLM,
      Keyword.put(Application.get_env(:levelup, Levelup.LLM), :anthropic_workspace_id, "wrkspc_1")
    )

    Req.Test.stub(Anthropic, fn conn ->
      assert ["wrkspc_1"] = Plug.Conn.get_req_header(conn, "anthropic-workspace-id")
      Req.Test.json(conn, %{"content" => [%{"type" => "text", "text" => "ok"}]})
    end)

    assert {:ok, "ok"} = Anthropic.complete(@request)
  end

  @tag :capture_log
  test "logs the provider's reason for a rejected key" do
    Req.Test.stub(Anthropic, fn conn ->
      conn
      |> Plug.Conn.put_status(401)
      |> Req.Test.json(%{
        "error" => %{"type" => "authentication_error", "message" => "invalid x-api-key"}
      })
    end)

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        assert {:error, {:http, 401}} = Anthropic.complete(@request)
      end)

    assert log =~ "Anthropic returned 401: invalid x-api-key"
    refute log =~ "test-key"
  end

  test "maps HTTP errors" do
    Req.Test.stub(
      Anthropic,
      &(&1 |> Plug.Conn.put_status(529) |> Req.Test.json(%{"error" => "overloaded"}))
    )

    assert {:error, {:http, 529}} = Anthropic.complete(@request)
  end

  test "maps transport errors" do
    Req.Test.stub(Anthropic, &Req.Test.transport_error(&1, :timeout))
    assert {:error, :timeout} = Anthropic.complete(@request)

    Req.Test.stub(Anthropic, &Req.Test.transport_error(&1, :econnrefused))
    assert {:error, {:transport, :econnrefused}} = Anthropic.complete(@request)
  end

  test "reports an answer cut off by the token limit" do
    Req.Test.stub(
      Anthropic,
      &Req.Test.json(&1, %{
        "content" => [%{"type" => "text", "text" => ~s({"summary": "Half)}],
        "stop_reason" => "max_tokens"
      })
    )

    assert {:error, :truncated} = Anthropic.complete(@request)
  end

  test "treats an answer without text as empty" do
    Req.Test.stub(Anthropic, &Req.Test.json(&1, %{"content" => []}))
    assert {:error, :empty_response} = Anthropic.complete(@request)
  end

  test "refuses to call without an API key" do
    Application.put_env(
      :levelup,
      Levelup.LLM,
      Keyword.put(Application.get_env(:levelup, Levelup.LLM), :anthropic_api_key, nil)
    )

    refute Anthropic.configured?()
    assert {:error, :no_api_key} = Anthropic.complete(@request)
  end
end
