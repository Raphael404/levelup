defmodule Levelup.Planning.ContentTest do
  use ExUnit.Case, async: true

  alias Levelup.Planning.Content
  alias Levelup.Planning.Path.Entry

  defp entry(attrs) do
    struct!(
      Entry,
      Map.merge(
        %{
          skill_id: 10,
          kind: :learn,
          reason: :missing,
          target_level: :intermediate,
          estimate_minutes: 600,
          sessions: 20
        },
        attrs
      )
    )
  end

  test "builds on a known sibling skill" do
    %{focus: focus} = Content.for_entry(entry(%{transfer_from: 9}))
    assert focus =~ "You already know React.js"
    assert focus =~ "Vue.js"
  end

  test "frames prerequisites as foundations" do
    %{focus: focus, exercise: exercise} =
      Content.for_entry(entry(%{reason: :prerequisite, target_level: :beginner}))

    assert focus =~ "Foundation for what comes next"
    assert exercise =~ "without copying from a tutorial"
  end

  test "level-ups start from the current level" do
    %{focus: focus, exercise: exercise} =
      Content.for_entry(
        entry(%{
          kind: :level_up,
          reason: :level_up,
          current_level: :beginner,
          target_level: :advanced
        })
      )

    assert focus =~ "at beginner level"
    assert focus =~ "Aim for advanced"
    assert exercise =~ "the way an expert would"
  end

  test "new skills start from the ground up" do
    %{focus: focus, exercise: exercise} = Content.for_entry(entry(%{}))
    assert focus =~ "from the ground up"
    assert exercise =~ "tiny project in Vue.js"
  end
end
