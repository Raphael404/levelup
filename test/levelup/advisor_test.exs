defmodule Levelup.AdvisorTest do
  # Shares the gateway process with other tests, so not async.
  use Levelup.DataCase, async: false

  import Levelup.Fixtures
  import Mox

  alias Levelup.Advisor
  alias Levelup.Advisor.{Answer, Review}
  alias Levelup.LLM.Gateway
  alias Levelup.Planning
  alias Levelup.Skills.Goal

  @moduletag :capture_log

  setup :set_mox_from_context
  setup :verify_on_exit!

  setup do
    Gateway.reset()
    on_exit(&Gateway.reset/0)
    stub(Levelup.LLM.Mock, :configured?, fn -> true end)

    profile = profile_fixture()
    {:ok, %{steps: steps}} = Planning.replan(profile, "First path")
    %{profile: profile, steps: steps, ids: Enum.map(steps, & &1.skill_id)}
  end

  defp answer(json),
    do: expect(Levelup.LLM.Mock, :complete, fn _request, _opts -> {:ok, json} end)

  describe "review/1" do
    test "stores validated notes on the steps", %{profile: profile, ids: [first, second | _]} do
      answer("""
      Here you go:
      ```json
      {"summary": "Solid plan.",
       "steps": [{"skill_id": #{first}, "focus": "Async first.", "exercise": "Build a CLI."},
                 {"skill_id": 999999, "focus": "Invented", "exercise": "Invented"}],
       "skips": [{"skill_id": #{second}, "reason": "You know it."}]}
      ```
      """)

      assert {:ok, %Review{source: :llm, summary: "Solid plan.", dropped: 1} = review} =
               Advisor.review(profile)

      assert Map.keys(review.notes) == [first]
      assert [%{skill_id: ^second}] = review.skips

      step = profile |> Planning.list_steps() |> Enum.find(&(&1.skill_id == first))
      assert %{focus: "Async first.", exercise: "Build a CLI.", content_source: :advisor} = step
    end

    test "writes notes for the next steps only", %{profile: profile, ids: ids} do
      {next, [beyond | _]} = Enum.split(ids, 4)

      expect(Levelup.LLM.Mock, :complete, fn request, _opts ->
        [%{content: prompt}] = request.messages
        assert prompt =~ ~s("later_steps")

        notes =
          Enum.map(next ++ [beyond], &%{skill_id: &1, focus: "Focus #{&1}", exercise: "Do #{&1}"})

        {:ok, Jason.encode!(%{summary: "Good.", steps: notes, skips: []})}
      end)

      assert {:ok, review} = Advisor.review(profile)
      assert Enum.sort(Map.keys(review.notes)) == Enum.sort(next)
      assert review.dropped == 1
    end

    test "falls back when the answer isn't JSON", %{profile: profile} do
      answer("Learn Python, then the rest.")

      assert {:fallback, %Review{source: :engine, summary: summary}, :invalid_output} =
               Advisor.review(profile)

      assert summary =~ "steps left"
    end

    test "falls back when the JSON has the wrong shape", %{profile: profile} do
      answer(~s({"steps": "all of them"}))
      assert {:fallback, %Review{source: :engine}, :invalid_output} = Advisor.review(profile)
    end

    test "falls back when every note is about an unknown skill", %{profile: profile} do
      answer(
        ~s({"summary": "x", "steps": [{"skill_id": 999999, "focus": "a", "exercise": "b"}], "skips": []})
      )

      assert {:fallback, _review, :invalid_output} = Advisor.review(profile)
    end

    test "falls back during an outage and keeps engine content", %{profile: profile} do
      :ok = Gateway.set_fault(:server_error)

      assert {:fallback, %Review{source: :engine}, {:http, 503}} = Advisor.review(profile)
      assert profile |> Planning.list_steps() |> Enum.all?(&(&1.content_source == :engine))
    end

    test "falls back without an API key", %{profile: profile} do
      expect(Levelup.LLM.Mock, :complete, fn _, _ -> {:error, :no_api_key} end)
      assert {:fallback, _review, :no_api_key} = Advisor.review(profile)
    end
  end

  describe "challenge/2" do
    test "offers a valid reorder", %{profile: profile, ids: ids} do
      valid = swap_first_independent_pair(ids)
      answer(Jason.encode!(%{answer: "Swap those two.", proposed_order: valid}))

      assert {:ok, %Answer{guard: :valid, proposed_order: ^valid}} =
               Advisor.challenge(profile, "Can I swap two steps?")

      assert {:ok, %{revision: %{reason: "Advisor reorder"}}} =
               Advisor.apply_order(profile, valid)
    end

    test "rejects a reorder that breaks a prerequisite", %{profile: profile, ids: ids} do
      answer(Jason.encode!(%{answer: "Reverse it all.", proposed_order: Enum.reverse(ids)}))

      assert {:ok, %Answer{guard: {:rejected, why}, proposed_order: nil, text: "Reverse it all."}} =
               Advisor.challenge(profile, "Why this order?")

      assert why =~ "builds on"
    end

    test "rejects a reorder with invented or missing steps", %{profile: profile, ids: ids} do
      answer(Jason.encode!(%{answer: "Add this.", proposed_order: [999_999 | tl(ids)]}))

      assert {:ok, %Answer{guard: {:rejected, "it didn't list exactly the steps on your path"}}} =
               Advisor.challenge(profile, "Anything missing?")
    end

    test "explains a prerequisite from the graph when the model is down", %{profile: profile} do
      :ok = Gateway.set_fault(:timeout)

      assert {:fallback, %Answer{source: :engine, text: text}, :timeout} =
               Advisor.challenge(profile, "Why Python before LangChain?")

      assert text =~ "LangChain builds on Python"
    end
  end

  describe "interpret_goal/1" do
    test "keeps only real skills" do
      answer(
        ~s({"targets": [{"skill_id": 75, "level": "advanced"}, {"skill_id": 424242, "level": "beginner"}]})
      )

      assert {:ok, [%Goal.Target{skill_id: 75, level: :advanced}]} =
               Advisor.interpret_goal("Python backend")
    end

    test "falls back to keyword matching" do
      :ok = Gateway.set_fault(:malformed_output)

      assert {:fallback, targets, :invalid_output} =
               Advisor.interpret_goal("Build a chatbot with Python and Docker")

      ids = Enum.map(targets, & &1.skill_id)
      assert 75 in ids
      assert 13 in ids
      assert 1319 in ids
    end

    test "reports when nothing matches" do
      :ok = Gateway.set_fault(:server_error)
      assert {:error, :no_match} = Advisor.interpret_goal("knit a scarf")
    end
  end

  # Swaps the first two neighbouring steps that don't depend on each other.
  defp swap_first_independent_pair(ids) do
    graph = Levelup.Skills.graph()

    0..(length(ids) - 2)
    |> Enum.map(fn i ->
      ids |> List.replace_at(i, Enum.at(ids, i + 1)) |> List.replace_at(i + 1, Enum.at(ids, i))
    end)
    |> Enum.find(&(Levelup.Planning.Path.violations(graph, &1) == [])) ||
      flunk("no independent pair on the fixture path")
  end
end
