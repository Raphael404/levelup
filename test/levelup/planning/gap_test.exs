defmodule Levelup.Planning.GapTest do
  use ExUnit.Case, async: true

  alias Levelup.Planning.Gap
  alias Levelup.Planning.Gap.Item
  alias Levelup.Skills.{Goal, Graph, Skill}
  alias Levelup.Skills.Goal.Target

  # JavaScript(7) ─┬─ Node.js(33) ── Next.js(113)
  #                ├─ React.js(9)
  #                └─ Vue.js(10)
  # SQL(92) ── PostgreSQL(14)
  # Docker(13)
  @graph Graph.new([
           %Skill{id: 7, name: "JavaScript"},
           %Skill{id: 33, name: "Node.js", parent_id: 7},
           %Skill{id: 113, name: "Next.js", parent_id: 33},
           %Skill{id: 9, name: "React.js", parent_id: 7},
           %Skill{id: 10, name: "Vue.js", parent_id: 7},
           %Skill{id: 92, name: "SQL"},
           %Skill{id: 14, name: "PostgreSQL", parent_id: 92},
           %Skill{id: 13, name: "Docker"}
         ])

  defp goal(targets) do
    %Goal{
      id: "test",
      kind: :role,
      name: "Test",
      targets: Enum.map(targets, fn {id, level} -> %Target{skill_id: id, level: level} end)
    }
  end

  defp reasons(%Gap{items: items}), do: Map.new(items, &{&1.skill_id, &1.reason})

  describe "analyse/4" do
    test "puts prerequisites before the skills that need them" do
      gap = Gap.analyse(@graph, goal([{113, :intermediate}]), %{})

      assert Gap.skill_ids(gap) == [7, 33, 113]
      assert reasons(gap) == %{7 => :prerequisite, 33 => :prerequisite, 113 => :missing}
      assert %Item{required_by: [113], target_level: :beginner} = hd(gap.items)
    end

    test "covers skills known at the target level" do
      gap = Gap.analyse(@graph, goal([{14, :intermediate}]), %{92 => :advanced, 14 => :advanced})

      assert gap.items == []
      assert gap.covered == [92, 14]
    end

    test "asks to level up skills known below the target" do
      gap = Gap.analyse(@graph, goal([{14, :advanced}]), %{92 => :expert, 14 => :beginner})

      assert [
               %Item{
                 skill_id: 14,
                 reason: :level_up,
                 current_level: :beginner,
                 target_level: :advanced
               }
             ] =
               gap.items
    end

    test "treats a fluent child skill as proof of its ancestors" do
      gap = Gap.analyse(@graph, goal([{113, :intermediate}]), %{9 => :expert})

      # JavaScript is implied by React.js; Node.js is still a prerequisite.
      assert Gap.skill_ids(gap) == [33, 113]
    end

    test "suggests transfer from the strongest known sibling" do
      gap =
        Gap.analyse(@graph, goal([{10, :intermediate}]), %{
          7 => :expert,
          9 => :expert,
          33 => :intermediate
        })

      assert [%Item{skill_id: 10, transfer_from: 9}] = gap.items
    end

    test "doesn't transfer from beginner-level siblings" do
      gap = Gap.analyse(@graph, goal([{10, :intermediate}]), %{7 => :expert, 9 => :beginner})

      assert [%Item{skill_id: 10, transfer_from: nil}] = gap.items
    end

    test "a goal target that is also a prerequisite keeps the higher level" do
      gap = Gap.analyse(@graph, goal([{113, :beginner}, {7, :advanced}]), %{})

      assert %Item{reason: :missing, target_level: :advanced} =
               Enum.find(gap.items, &(&1.skill_id == 7))
    end

    test "honours skills the learner added or removed" do
      gap =
        Gap.analyse(@graph, goal([{14, :intermediate}]), %{92 => :advanced}, %{
          add: [13],
          remove: [14]
        })

      assert reasons(gap) == %{13 => :added}
      assert gap.removed == [14]
    end

    test "ignores removals of skills the goal doesn't need" do
      gap = Gap.analyse(@graph, goal([{13, :beginner}]), %{}, %{add: [], remove: [7]})

      assert gap.removed == []
      assert Gap.skill_ids(gap) == [13]
    end
  end
end
