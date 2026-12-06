defmodule Levelup.SkillsTest do
  use ExUnit.Case, async: true

  alias Levelup.Skills
  alias Levelup.Skills.{Catalog, Goal, Graph}

  doctest Levelup.Skills.Level

  describe "catalog" do
    test "every curated goal points at real skills" do
      for goal <- Skills.list_goals(), target <- goal.targets do
        assert Skills.skill?(target.skill_id), "#{goal.id} targets unknown skill"
      end
    end

    test "fails loudly on a broken goals file" do
      path = Path.join(System.tmp_dir!(), "goals-#{System.unique_integer([:positive])}.json")

      File.write!(
        path,
        ~s([{"id": "x", "kind": "role", "name": "X", "targets": [{"skill_id": 999999, "level": "beginner"}]}])
      )

      on_exit(fn -> File.rm(path) end)

      assert {:error, {:invalid_target, _}} = Catalog.load(goals_path: path)
    end
  end

  describe "fetch_goal/1" do
    test "finds curated goals by kind and id" do
      assert {:ok, %Goal{name: "AI Engineer", kind: :role}} =
               Skills.fetch_goal({:role, "ai-engineer"})

      assert :error = Skills.fetch_goal({:project, "ai-engineer"})
    end

    test "builds a stack goal from any skill" do
      assert {:ok, %Goal{kind: :stack, name: "Learn Golang"} = goal} =
               Skills.fetch_goal({:stack, 52})

      assert Goal.skill_ids(goal) == [52]
    end

    test "rejects unknown references" do
      assert :error = Skills.fetch_goal({:stack, 999_999})
      assert :error = Skills.fetch_goal(:nonsense)
    end
  end

  test "skill_name/1 falls back for unknown ids" do
    assert Skills.skill_name(33) == "Node.js"
    assert Skills.skill_name(-1) == "Unknown skill"
  end

  test "graph/0 is the organisers' graph" do
    assert Graph.ancestors(Skills.graph(), 113) == [7, 33]
  end
end
