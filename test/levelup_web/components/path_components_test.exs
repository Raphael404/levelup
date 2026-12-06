defmodule LevelupWeb.PathComponentsTest do
  use ExUnit.Case, async: true

  alias LevelupWeb.PathComponents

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
end
