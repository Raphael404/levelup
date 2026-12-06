defmodule Levelup.PlanningTest do
  use Levelup.DataCase, async: false

  import Levelup.Fixtures

  alias Levelup.Planning
  alias Levelup.Planning.{Progress, Revision, Step}
  alias Levelup.Profiles

  # AI Engineer goal; the fixture knows JavaScript, TypeScript, React.js, Node.js.
  @python 75
  @rag 1319

  describe "gap/1" do
    test "analyses the profile against its goal" do
      {:ok, gap} = Planning.gap(profile_fixture())
      ids = Enum.map(gap.items, & &1.skill_id)

      assert @python in ids
      assert @rag in ids
      refute 7 in ids
    end
  end

  describe "replan/3" do
    test "builds the first path and records revision 1" do
      profile = profile_fixture()

      assert {:ok, %{steps: steps, revision: %Revision{number: 1, reason: "First path"}}} =
               Planning.replan(profile, "First path")

      assert Enum.map(steps, & &1.position) == Enum.to_list(1..length(steps))
      assert Enum.all?(steps, &(&1.status == :pending and &1.focus != nil))
    end

    test "keeps progress of steps that survive and records the diff" do
      profile = profile_fixture()
      {:ok, %{steps: steps}} = Planning.replan(profile, "First path")
      python = Enum.find(steps, &(&1.skill_id == @python))
      {:ok, _} = Planning.log_session(profile, python)

      {:ok, profile} = Profiles.adjust_gap(profile, @rag, :remove)
      {:ok, %{steps: steps, revision: revision}} = Planning.replan(profile, "Removed RAG")

      assert %Step{sessions_done: 1, status: :in_progress} =
               Enum.find(steps, &(&1.skill_id == @python))

      refute Enum.any?(steps, &(&1.skill_id == @rag))
      assert %Revision{number: 2, reason: "Removed RAG", removed: [@rag], added: []} = revision
    end

    test "records nothing when the path didn't change" do
      profile = profile_fixture()
      {:ok, _} = Planning.replan(profile, "First path")

      assert {:ok, %{revision: nil}} = Planning.replan(profile, "Same again")
      assert length(Planning.list_revisions(profile)) == 1
    end

    test "keeps finished steps as history at the top" do
      profile = profile_fixture()
      {:ok, %{steps: steps}} = Planning.replan(profile, "First path")
      last = List.last(steps)
      {:ok, _} = Planning.complete_step(profile, last)

      {:ok, %{steps: [first | _]}} = Planning.replan(profile, "Rebuild")
      assert first.id == last.id
      assert first.status == :done
    end

    test "applies an advisor order without breaking prerequisites" do
      profile = profile_fixture()
      {:ok, %{steps: steps}} = Planning.replan(profile, "First path")
      reversed = steps |> Enum.map(& &1.skill_id) |> Enum.reverse()

      {:ok, %{steps: steps}} = Planning.replan(profile, "Advisor order", order: reversed)

      assert Levelup.Planning.Path.violations(
               Levelup.Skills.graph(),
               Enum.map(steps, & &1.skill_id)
             ) == []
    end

    test "fails without a goal" do
      profile = %{profile_fixture() | goal_kind: :custom, custom_targets: []}
      assert {:error, :no_goal} = Planning.replan(profile, "x")
    end

    test "notifies subscribers" do
      profile = profile_fixture()
      Planning.subscribe(profile)
      {:ok, _} = Planning.replan(profile, "First path")

      profile_id = profile.id
      assert_receive {:path_updated, ^profile_id}
    end
  end

  describe "step progress" do
    setup do
      profile = profile_fixture()
      {:ok, %{steps: steps}} = Planning.replan(profile, "First path")
      %{profile: profile, steps: steps}
    end

    test "sessions move a step to in progress, the last one completes it", %{
      profile: profile,
      steps: [step | _]
    } do
      step = %{step | sessions: 2}
      {:ok, step} = Planning.log_session(profile, step)
      assert %Step{status: :in_progress, sessions_done: 1} = step

      {:ok, step} = Planning.log_session(profile, step)
      assert %Step{status: :done, sessions_done: 2, completed_at: %DateTime{}} = step
    end

    test "next_step/1 prefers the step in progress", %{
      profile: profile,
      steps: [first, second | _]
    } do
      assert Planning.next_step([first, second]).id == first.id

      {:ok, second} = Planning.log_session(profile, second)
      assert Planning.next_step([first, second]).id == second.id
    end

    test "skip and reopen", %{profile: profile, steps: [step | _]} do
      {:ok, step} = Planning.skip_step(profile, step)
      assert step.status == :skipped

      {:ok, step} = Planning.reopen_step(profile, step)
      assert step.status == :pending
    end
  end

  describe "progress/3" do
    test "counts sessions and moves the finish date after missed days" do
      now = ~U[2026-12-10 08:00:00Z]

      steps = [
        %Step{
          status: :done,
          sessions: 4,
          sessions_done: 4,
          last_session_at: ~U[2026-12-07 08:00:00Z]
        },
        %Step{status: :in_progress, sessions: 4, sessions_done: 1},
        %Step{status: :pending, sessions: 2, sessions_done: 0},
        %Step{status: :skipped, sessions: 9, sessions_done: 0}
      ]

      assert %Progress{
               done_steps: 2,
               total_steps: 4,
               percent: 50,
               sessions_left: 5,
               minutes_left: 100,
               finish_on: ~D[2026-12-15],
               days_idle: 3
             } = Planning.progress(steps, 20, now)
    end

    test "an empty path is complete" do
      assert %Progress{percent: 100, finish_on: nil, days_idle: nil} = Planning.progress([], 20)
    end
  end
end
