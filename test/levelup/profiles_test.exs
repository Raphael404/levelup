defmodule Levelup.ProfilesTest do
  use Levelup.DataCase, async: false

  import Levelup.Fixtures

  alias Levelup.Profiles
  alias Levelup.Profiles.Profile
  alias Levelup.Skills.Goal

  describe "create_profile/1" do
    test "stores skills with levels and years" do
      profile = profile_fixture()

      assert %Profile{name: "Sample learner", daily_minutes: 20} = profile

      assert Profiles.known_levels(profile) == %{
               7 => :expert,
               26 => :advanced,
               9 => :expert,
               33 => :intermediate
             }

      assert Enum.find(profile.skills, &(&1.skill_id == 26)).years == 6
    end

    test "rejects skills outside the graph" do
      assert {:error, changeset} =
               Profiles.create_profile(%{
                 "name" => "X",
                 "goal_kind" => "stack",
                 "goal_ref" => "52",
                 "skills" => %{
                   "0" => %{"skill_id" => 999_999, "level" => "beginner", "years" => 1}
                 }
               })

      assert %{skills: [%{skill_id: ["is not in the skill graph"]}]} = errors_on(changeset)
    end

    test "rejects the same skill twice" do
      assert {:error, changeset} =
               Profiles.create_profile(%{
                 "name" => "X",
                 "goal_kind" => "stack",
                 "goal_ref" => "52",
                 "skills" => %{
                   "0" => %{"skill_id" => 7, "level" => "beginner", "years" => 1},
                   "1" => %{"skill_id" => 7, "level" => "expert", "years" => 2}
                 }
               })

      assert "lists the same skill twice" in errors_on(changeset).skills
    end

    test "validates the goal reference for its kind" do
      assert {:error, cs} =
               Profiles.create_profile(%{
                 "name" => "X",
                 "goal_kind" => "role",
                 "goal_ref" => "astronaut"
               })

      assert %{goal_ref: ["is not a known role"]} = errors_on(cs)

      assert {:error, cs} =
               Profiles.create_profile(%{
                 "name" => "X",
                 "goal_kind" => "stack",
                 "goal_ref" => "abc"
               })

      assert %{goal_ref: ["is not a known skill"]} = errors_on(cs)
    end

    test "bounds the daily time budget" do
      assert {:error, cs} = profile_attempt(%{"daily_minutes" => 5})
      assert %{daily_minutes: [_]} = errors_on(cs)
    end
  end

  describe "update_profile/2" do
    test "drops skills through the drop param" do
      profile = profile_fixture()

      {:ok, updated} =
        Profiles.update_profile(profile, %{
          "skills" =>
            profile.skills
            |> Enum.with_index()
            |> Map.new(fn {s, i} -> {"#{i}", %{"id" => s.id}} end),
          "skills_drop" => ["0"]
        })

      assert length(updated.skills) == 3
    end
  end

  describe "goal/1" do
    test "resolves curated, stack and custom goals" do
      profile = profile_fixture()
      assert {:ok, %Goal{id: "ai-engineer"}} = Profiles.goal(profile)

      {:ok, stack} =
        Profiles.update_profile(profile, %{"goal_kind" => "stack", "goal_ref" => "52"})

      assert {:ok, %Goal{kind: :stack, name: "Learn Golang"}} = Profiles.goal(stack)

      {:ok, custom} =
        Profiles.set_custom_goal(profile, "Build a voice assistant", [
          %Goal.Target{skill_id: 75, level: :intermediate}
        ])

      assert {:ok, %Goal{kind: :custom, name: "Build a voice assistant"} = goal} =
               Profiles.goal(custom)

      assert Goal.skill_ids(goal) == [75]
    end

    test "a custom goal needs at least one skill" do
      assert {:error, cs} = Profiles.set_custom_goal(profile_fixture(), "Something vague", [])
      assert %{custom_targets: ["no matching skills found"]} = errors_on(cs)
    end
  end

  describe "adjust_gap/3" do
    test "records add and remove, replacing earlier choices" do
      profile = profile_fixture()

      {:ok, profile} = Profiles.adjust_gap(profile, 19, :add)
      {:ok, profile} = Profiles.adjust_gap(profile, 612, :remove)
      assert Profiles.adjustments(profile) == %{add: [19], remove: [612]}

      {:ok, profile} = Profiles.adjust_gap(profile, 19, :remove)

      assert %{add: [], remove: removed} = Profiles.adjustments(profile)
      assert Enum.sort(removed) == [19, 612]

      {:ok, profile} = Profiles.reset_gap_adjustment(profile, 19)
      assert Profiles.adjustments(profile) == %{add: [], remove: [612]}
    end

    test "rejects unknown skills" do
      assert {:error, cs} = Profiles.adjust_gap(profile_fixture(), 999_999, :add)
      assert %{skill_id: ["is not in the skill graph"]} = errors_on(cs)
    end
  end

  defp profile_attempt(attrs) do
    %{"name" => "X", "goal_kind" => "stack", "goal_ref" => "52"}
    |> Map.merge(attrs)
    |> Profiles.create_profile()
  end
end
