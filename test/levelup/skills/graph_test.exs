defmodule Levelup.Skills.GraphTest do
  use ExUnit.Case, async: true

  alias Levelup.Skills.{Graph, Skill}

  # JavaScript ── Node.js ── Next.js
  #            └─ React.js
  #            └─ Vue.js
  # SQL ── PostgreSQL
  @skills [
    %Skill{id: 7, name: "JavaScript"},
    %Skill{id: 33, name: "Node.js", parent_id: 7},
    %Skill{id: 113, name: "Next.js", parent_id: 33},
    %Skill{id: 9, name: "React.js", parent_id: 7},
    %Skill{id: 10, name: "Vue.js", parent_id: 7},
    %Skill{id: 92, name: "SQL"},
    %Skill{id: 14, name: "PostgreSQL", parent_id: 92}
  ]

  setup do
    %{graph: Graph.new(@skills)}
  end

  describe "new/1" do
    test "drops parent links to skills that don't exist" do
      graph = Graph.new([%Skill{id: 1, name: "Orphan", parent_id: 999}])

      assert {:ok, %Skill{parent_id: nil}} = Graph.fetch(graph, 1)
    end

    test "cuts cycles so every walk terminates" do
      graph =
        Graph.new([
          %Skill{id: 1, name: "A", parent_id: 2},
          %Skill{id: 2, name: "B", parent_id: 1}
        ])

      assert length(Graph.ancestors(graph, 1)) <= 1
      assert length(Graph.ancestors(graph, 2)) <= 1
    end
  end

  describe "from_json/1" do
    test "reads the organisers' file" do
      json = File.read!(Path.join([__DIR__, "../../../priv/data/skills.json"]))

      assert {:ok, graph} = Graph.from_json(json)
      assert {:ok, %Skill{name: "Next.js", parent_id: 33}} = Graph.fetch(graph, 113)
    end

    test "rejects malformed entries" do
      assert {:error, {:invalid_skill, %{"id" => "x"}}} = Graph.from_json(~s([{"id": "x"}]))
      assert {:error, :expected_a_list} = Graph.from_json(~s({"id": 1}))
    end
  end

  describe "ancestors/2" do
    test "lists prerequisites from the root down", %{graph: graph} do
      assert Graph.ancestors(graph, 113) == [7, 33]
    end

    test "is empty for roots and unknown ids", %{graph: graph} do
      assert Graph.ancestors(graph, 7) == []
      assert Graph.ancestors(graph, 12_345) == []
    end
  end

  describe "siblings/2" do
    test "returns skills under the same parent", %{graph: graph} do
      assert Enum.sort(Graph.siblings(graph, 9)) == [10, 33]
    end

    test "treats unrelated roots as not related", %{graph: graph} do
      assert Graph.siblings(graph, 7) == []
    end
  end

  describe "depth/2" do
    test "counts ancestors", %{graph: graph} do
      assert Graph.depth(graph, 7) == 0
      assert Graph.depth(graph, 113) == 2
    end
  end

  describe "search/3" do
    test "ranks exact and prefix matches first", %{graph: graph} do
      assert [%Skill{name: "Node.js"} | _] = Graph.search(graph, "node")
      assert graph |> Graph.search("js") |> Enum.map(& &1.name) |> Enum.member?("Next.js")
    end

    test "returns nothing for a blank query", %{graph: graph} do
      assert Graph.search(graph, "   ") == []
    end
  end
end
