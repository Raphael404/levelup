defmodule Levelup.Planning.PathTest do
  use ExUnit.Case, async: true

  alias Levelup.Planning.{Gap, Path}
  alias Levelup.Planning.Path.Entry
  alias Levelup.Skills.{Goal, Graph, Skill}
  alias Levelup.Skills.Goal.Target

  doctest Levelup.Planning.Path

  # JavaScript(7) ── Node.js(33) ── Next.js(113)
  # SQL(92) ── PostgreSQL(14)
  # Docker(13)
  @graph Graph.new([
           %Skill{id: 7, name: "JavaScript"},
           %Skill{id: 33, name: "Node.js", parent_id: 7},
           %Skill{id: 113, name: "Next.js", parent_id: 33},
           %Skill{id: 92, name: "SQL"},
           %Skill{id: 14, name: "PostgreSQL", parent_id: 92},
           %Skill{id: 13, name: "Docker"}
         ])

  describe "order/3" do
    test "follows the preferred order when it is valid" do
      assert Path.order(@graph, [13, 92, 14], [92, 14, 13]) == [92, 14, 13]
    end

    test "pulls a prerequisite up to just before the first skill that needs it" do
      # The advisor wants Next.js first; JavaScript and Node.js must precede it.
      assert Path.order(@graph, [7, 33, 113, 13], [113, 13, 7, 33]) == [7, 33, 113, 13]
    end

    test "never returns an order with violations" do
      ids = [7, 33, 113, 92, 14, 13]

      for preferred <- Enum.map(1..30, fn _ -> Enum.shuffle(ids) end) do
        assert Path.violations(@graph, Path.order(@graph, ids, preferred)) == []
      end
    end

    test "places ids missing from the preference after the preferred ones" do
      assert Path.order(@graph, [13, 92], [92]) == [92, 13]
    end
  end

  describe "violations/2" do
    test "lists skills placed before their prerequisites" do
      assert Path.violations(@graph, [113, 33, 7]) == [{113, 7}, {113, 33}, {33, 7}]
      assert Path.violations(@graph, [7, 33, 113]) == []
    end
  end

  describe "diff/2" do
    test "reports added, removed and moved skills" do
      assert Path.diff([1, 2, 3, 4], [2, 3, 4, 1, 5]) == %{added: [5], removed: [], moved: [1]}
      assert Path.diff([1, 2, 3], [1, 3]) == %{added: [], removed: [2], moved: []}
      assert Path.unchanged?(Path.diff([1, 2], [1, 2]))
    end
  end

  describe "build/3" do
    test "turns gap items into sized entries" do
      goal = %Goal{
        id: "g",
        kind: :role,
        name: "G",
        targets: [%Target{skill_id: 113, level: :intermediate}]
      }

      gap = Gap.analyse(@graph, goal, %{7 => :expert})

      assert [
               %Entry{
                 skill_id: 33,
                 kind: :learn,
                 reason: :prerequisite,
                 estimate_minutes: 240,
                 sessions: 8
               },
               %Entry{skill_id: 113, reason: :missing, estimate_minutes: 600, sessions: 20}
             ] = Path.build(@graph, gap, daily_minutes: 30)
    end

    test "level-ups cost the difference between levels" do
      goal = %Goal{
        id: "g",
        kind: :role,
        name: "G",
        targets: [%Target{skill_id: 13, level: :expert}]
      }

      gap = Gap.analyse(@graph, goal, %{13 => :advanced})

      assert [%Entry{kind: :level_up, estimate_minutes: 900, sessions: 45}] =
               Path.build(@graph, gap)
    end
  end
end
