defmodule Levelup.LLM.ModelsTest do
  # Changes application env, so not async.
  use ExUnit.Case, async: false

  alias Levelup.LLM.Models
  alias Levelup.LLM.Models.Model

  setup do
    original = Application.get_env(:levelup, Levelup.LLM)
    on_exit(fn -> Application.put_env(:levelup, Levelup.LLM, original) end)

    put_config(
      providers: [anthropic: Levelup.LLM.Anthropic, openai: Levelup.LLM.OpenAI],
      models: [
        {:anthropic, "claude-haiku-5-5", "Claude Haiku"},
        {:openai, "gpt-5-mini", "GPT-5 mini"},
        {:unknown, "ghost", "Not a provider"}
      ],
      anthropic_api_key: nil,
      openai_api_key: nil,
      openai_base_url: nil,
      default_provider: nil,
      default_model: nil
    )
  end

  defp put_config(changes) do
    Application.put_env(
      :levelup,
      Levelup.LLM,
      Keyword.merge(Application.get_env(:levelup, Levelup.LLM), changes)
    )
  end

  test "all/0 keeps models whose provider exists" do
    assert [
             %Model{id: "claude-haiku-5-5", module: Levelup.LLM.Anthropic},
             %Model{id: "gpt-5-mini"}
           ] = Models.all()
  end

  describe "default/0" do
    test "falls back to the first model when nothing is configured" do
      assert %Model{id: "claude-haiku-5-5"} = Models.default()
    end

    test "prefers the first model with a configured provider" do
      put_config(openai_api_key: "key")
      assert %Model{id: "gpt-5-mini"} = Models.default()
    end

    test "honours the chosen provider and model" do
      put_config(default_provider: :openai)
      assert %Model{id: "gpt-5-mini"} = Models.default()

      put_config(default_model: "claude-haiku-5-5")
      assert %Model{id: "claude-haiku-5-5"} = Models.default()
    end

    test "adds a model named in LEVELUP_LLM_MODEL that isn't in the list" do
      put_config(default_provider: :openai, default_model: "gpt-4o")

      assert %Model{id: "gpt-4o", provider: :openai, module: Levelup.LLM.OpenAI} =
               Models.default()
    end
  end

  test "available?/1 follows the provider's keys" do
    {:ok, gpt} = Models.fetch("gpt-5-mini")
    refute Models.available?(gpt)

    put_config(openai_api_key: "key")
    assert Models.available?(gpt)
  end

  test "labels and hints" do
    assert Models.provider_label(:openai) == "OpenAI"
    assert Models.provider_env(:anthropic) == "ANTHROPIC_API_KEY"
    assert Models.provider_env(:mistral) == "MISTRAL_API_KEY"
    assert :error = Models.fetch("nope")
  end
end
