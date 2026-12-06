defmodule Levelup.LLMTest do
  use ExUnit.Case, async: true

  alias Levelup.LLM

  describe "describe/1" do
    test "explains every error in plain words" do
      assert LLM.describe(:timeout) =~ "too long"
      assert LLM.describe(:no_api_key) =~ "no API key"
      assert LLM.describe(:circuit_open) =~ "paused"
      assert LLM.describe(:empty_response) =~ "empty"
      assert LLM.describe(:truncated) =~ "cut off"
      assert LLM.describe(:invalid_output) =~ "format"
      assert LLM.describe({:http, 429}) =~ "rate limited"
      assert LLM.describe({:http, 503}) =~ "(503)"
      assert LLM.describe({:http, 400}) =~ "rejected the request (400)"
      assert LLM.describe({:http, 401}) == "the API key was rejected (401)"
      assert LLM.describe({:transport, :econnrefused}) =~ "couldn't be reached"
      assert LLM.describe({:crashed, :boom}) =~ "crashed"
      assert LLM.describe(:anything_else) == "something went wrong"
    end
  end

  test "transient?/1 retries only errors that can go away" do
    assert LLM.transient?({:transport, :closed})
    refute LLM.transient?(:no_api_key)
    refute LLM.transient?(:invalid_output)
  end

  test "config/2 reads the app config with a default" do
    assert LLM.config(:default_model) == "mock-fast"
    assert LLM.config(:does_not_exist, :fallback) == :fallback
  end
end
