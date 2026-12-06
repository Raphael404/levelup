defmodule Levelup.LLM.GatewayTest do
  # The gateway is one named process shared by the app, so these run serially.
  use ExUnit.Case, async: false

  @moduletag :capture_log

  import Mox

  alias Levelup.LLM.{Gateway, Request}

  setup :set_mox_from_context
  setup :verify_on_exit!

  setup do
    Gateway.reset()
    stub(Levelup.LLM.Mock, :configured?, fn -> true end)
    :ok = Gateway.select_model("mock-fast")
    Gateway.subscribe()
    on_exit(&Gateway.reset/0)
    stub(Levelup.LLM.Mock, :configured?, fn -> true end)
    :ok
  end

  @request %Request{system: "test", messages: [%{role: :user, content: "hi"}]}

  test "returns the provider's answer, using the selected model" do
    expect(Levelup.LLM.Mock, :complete, fn @request, opts ->
      assert opts[:model] == "mock-fast"
      {:ok, "hello"}
    end)

    assert {:ok, "hello"} = Gateway.complete(@request)

    assert_receive {:llm_status,
                    %{breaker: :closed, recent: [%{result: :ok, attempts: 1, model: "mock-fast"}]}}
  end

  describe "select_model/1" do
    test "switches the model for the following calls and resets the breaker" do
      stub(Levelup.LLM.Mock, :complete, fn _, _ -> {:error, {:http, 500}} end)
      for _ <- 1..3, do: Gateway.complete(@request)
      assert %{breaker: :open} = Gateway.status()

      assert :ok = Gateway.select_model("mock-smart")
      assert %{breaker: :closed, failures: 0, model: %{id: "mock-smart"}} = Gateway.status()

      expect(Levelup.LLM.Mock, :complete, fn _, opts ->
        assert opts[:model] == "mock-smart"
        {:ok, "smarter"}
      end)

      assert {:ok, "smarter"} = Gateway.complete(@request)
    end

    test "rejects unknown and unconfigured models" do
      assert {:error, :unknown_model} = Gateway.select_model("gpt-9000")

      stub(Levelup.LLM.Mock, :configured?, fn -> false end)
      assert {:error, :not_configured} = Gateway.select_model("mock-smart")
    end

    test "status lists every model with its availability" do
      assert %{
               models: [
                 %{model: %{id: "mock-fast"}, available?: true},
                 %{model: %{id: "mock-smart"}}
               ]
             } =
               Gateway.status()
    end
  end

  test "retries a transient error once, then succeeds" do
    Levelup.LLM.Mock
    |> expect(:complete, fn _, _ -> {:error, {:http, 529}} end)
    |> expect(:complete, fn _, _ -> {:ok, "second time lucky"} end)

    assert {:ok, "second time lucky"} = Gateway.complete(@request)
    assert_receive {:llm_status, %{recent: [%{attempts: 2}]}}
  end

  test "doesn't retry errors that won't go away" do
    expect(Levelup.LLM.Mock, :complete, 1, fn _, _ -> {:error, {:http, 401}} end)

    assert {:error, {:http, 401}} = Gateway.complete(@request)
  end

  test "kills a hung request at the timeout" do
    stub(Levelup.LLM.Mock, :complete, fn _, _ -> Process.sleep(5_000) end)

    {micros, result} = :timer.tc(fn -> Gateway.complete(@request, max_attempts: 1) end)
    assert result == {:error, :timeout}
    # The provider would sleep 5 s; the gateway gives up after 200 ms.
    assert micros < 3_000_000
  end

  test "survives a crashing provider" do
    stub(Levelup.LLM.Mock, :complete, fn _, _ -> raise "boom" end)

    assert {:error, {:crashed, _}} = Gateway.complete(@request)
  end

  test "opens the circuit after repeated failures, then lets a probe through" do
    stub(Levelup.LLM.Mock, :complete, fn _, _ -> {:error, {:http, 500}} end)

    for _ <- 1..3, do: assert({:error, {:http, 500}} = Gateway.complete(@request))
    assert_receive {:llm_status, %{breaker: :open}}

    # While open, calls fail fast without touching the provider.
    expect(Levelup.LLM.Mock, :complete, 0, fn _, _ -> {:ok, "unused"} end)
    assert {:error, :circuit_open} = Gateway.complete(@request)

    # After the cool-down, one successful probe closes it again.
    Process.sleep(120)
    stub(Levelup.LLM.Mock, :complete, fn _, _ -> {:ok, "back"} end)
    assert {:ok, "back"} = Gateway.complete(@request)
    assert %{breaker: :closed, failures: 0} = Gateway.status()
  end

  test "a missing API key doesn't count as a failure" do
    stub(Levelup.LLM.Mock, :complete, fn _, _ -> {:error, :no_api_key} end)

    for _ <- 1..4, do: Gateway.complete(@request)
    assert %{breaker: :closed, failures: 0} = Gateway.status()
  end

  describe "fault injection" do
    test "server_error fails through the normal path" do
      expect(Levelup.LLM.Mock, :complete, 0, fn _, _ -> {:ok, "unused"} end)
      :ok = Gateway.set_fault(:server_error)

      assert {:error, {:http, 503}} = Gateway.complete(@request)
      assert %{fault: :server_error, failures: 1} = Gateway.status()
    end

    test "timeout hangs until the gateway gives up" do
      :ok = Gateway.set_fault(:timeout)
      assert {:error, :timeout} = Gateway.complete(@request, max_attempts: 1)
    end

    test "malformed_output returns prose instead of JSON" do
      :ok = Gateway.set_fault(:malformed_output)
      assert {:ok, text} = Gateway.complete(@request)
      refute String.contains?(text, "{")
    end

    test "rejects unknown faults" do
      assert_raise FunctionClauseError, fn -> Gateway.set_fault(:meteor) end
    end
  end
end
