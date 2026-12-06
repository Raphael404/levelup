defmodule LevelupWeb.PathComponentsTest do
  use ExUnit.Case, async: true

  alias LevelupWeb.PathComponents

  doctest LevelupWeb.PathComponents, only: [upcase_first: 1]

  describe "describe_diff/1" do
    test "keeps skill names as written" do
      assert PathComponents.describe_diff(%{added: [92], removed: [], moved: []}) == "Added SQL."
    end

    test "joins several kinds of change" do
      assert PathComponents.describe_diff(%{added: [13], removed: [75], moved: [7]}) ==
               "Added Docker; removed Python; moved JavaScript."
    end

    test "says when nothing changed" do
      assert PathComponents.describe_diff(%{added: [], removed: [], moved: []}) == "No changes."
    end
  end

  test "hours/1 formats durations" do
    assert PathComponents.hours(45) == "45 min"
    assert PathComponents.hours(120) == "2 h"
    assert PathComponents.hours(150) == "2.5 h"
  end

  describe "key_hint/1" do
    @model %Levelup.LLM.Models.Model{
      id: "gpt-5",
      provider: :openai,
      label: "GPT-5",
      module: Levelup.LLM.OpenAI
    }

    test "names the variable to check after a rejected key" do
      hint =
        PathComponents.key_hint(%{fault: nil, model: @model, recent: [%{result: {:http, 401}}]})

      assert hint =~ "OpenAI rejected the API key. Check OPENAI_API_KEY"
      refute hint =~ "The app is using the key"
    end

    test "stays quiet otherwise" do
      assert PathComponents.key_hint(%{fault: nil, model: @model, recent: [%{result: :ok}]}) ==
               nil

      assert PathComponents.key_hint(%{
               fault: :server_error,
               model: @model,
               recent: [%{result: {:http, 401}}]
             }) == nil
    end
  end
end
