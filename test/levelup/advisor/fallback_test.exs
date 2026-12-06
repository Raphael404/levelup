defmodule Levelup.Advisor.FallbackTest do
  use ExUnit.Case, async: true

  alias Levelup.Advisor.{Answer, Fallback, Review}
  alias Levelup.Planning.Step

  @steps [
    %Step{skill_id: 75, sessions: 10, sessions_done: 0, status: :pending},
    %Step{skill_id: 612, sessions: 4, sessions_done: 0, status: :pending, transfer_from: 430},
    %Step{skill_id: 13, sessions: 2, sessions_done: 0, status: :pending}
  ]

  test "review/2 summarises time and turns transfers into skip hints" do
    assert %Review{source: :engine, summary: summary, skips: [%{skill_id: 612, reason: reason}]} =
             Fallback.review(@steps, 30)

    assert summary =~ "3 steps left, about 8 hours: 16 sessions of 30 minutes"
    assert reason =~ "You know FastAPI"
  end

  describe "challenge/2" do
    test "explains a prerequisite in either order of mention" do
      assert %Answer{text: text} = Fallback.challenge(@steps, "Why LangChain after Python?")
      assert text =~ "LangChain builds on Python"
    end

    test "says when two skills are independent" do
      assert %Answer{text: text} = Fallback.challenge(@steps, "Docker or Python first?")
      assert text =~ "don't depend on each other"
    end

    test "explains the rules when no skills are named" do
      assert %Answer{text: text, guard: :none} =
               Fallback.challenge(@steps, "Is this order right?")

      assert text =~ "never comes before the skill it builds on"
    end
  end

  test "interpret_goal/1 matches names and common words" do
    ids = "An LLM agent in Go with SQL" |> Fallback.interpret_goal() |> Enum.map(& &1.skill_id)

    assert 1574 in ids
    assert 92 in ids
    assert Fallback.interpret_goal("knit a scarf") == []
  end
end
