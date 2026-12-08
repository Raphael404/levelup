defmodule LevelupWeb.ProfileLiveTest do
  # Uses the shared LLM gateway, so not async.
  use LevelupWeb.ConnCase, async: false

  import Levelup.Fixtures
  import Mox
  import Phoenix.LiveViewTest

  alias Levelup.LLM.Gateway
  alias Levelup.{Planning, Profiles}

  @moduletag :capture_log

  # LLM work runs in start_async; give slow CI machines time to finish it.
  @async_timeout 2_000

  setup :set_mox_from_context
  setup :verify_on_exit!

  setup do
    Gateway.reset()
    on_exit(&Gateway.reset/0)
    stub(Levelup.LLM.Mock, :configured?, fn -> true end)
    :ok = Gateway.select_model("mock-fast")
    :ok
  end

  describe "loading states" do
    test "the first HTTP render shows skeletons, the live render shows data", %{conn: conn} do
      profile = profile_fixture()

      assert conn |> get(~p"/") |> html_response(200) =~ ~s(id="profiles-skeleton")

      assert conn |> get(~p"/profiles/#{profile}") |> html_response(200) =~
               ~s(id="profile-skeleton")

      {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}")
      refute has_element?(view, "#profile-skeleton")
      assert has_element?(view, "#gap-75")
    end

    test "the review button shows progress until the advisor answers", %{conn: conn} do
      profile = profile_fixture()

      stub(Levelup.LLM.Mock, :complete, fn _, _ ->
        Process.sleep(150)
        {:error, {:http, 503}}
      end)

      {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}")
      html = view |> element("#review-button") |> render_click()

      assert html =~ "Reviewing…"
      assert has_element?(view, "#review-button[disabled]")
      assert has_element?(view, "#review-pending")

      assert render_async(view, @async_timeout) =~ "Built-in review"
      refute has_element?(view, "#review-pending")
      refute has_element?(view, "#review-button[disabled]")
    end
  end

  describe "review scope" do
    test "reviews the next steps by default, or the whole path on request", %{conn: conn} do
      profile = profile_fixture()
      test_pid = self()

      stub(Levelup.LLM.Mock, :complete, fn request, _ ->
        [%{content: prompt}] = request.messages
        send(test_pid, {:later_steps, prompt =~ ~s("later_steps":[])})
        {:error, {:http, 503}}
      end)

      {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}")
      assert has_element?(view, "#review-button", "Review next 4 steps")

      view |> element("#review-button") |> render_click()
      assert_receive {:later_steps, false}, @async_timeout
      render_async(view, @async_timeout)

      html = view |> element("#review-all-button") |> render_click()
      assert html =~ "whole path"
      assert_receive {:later_steps, true}, @async_timeout
      render_async(view, @async_timeout)
    end
  end

  describe "home" do
    test "lists profiles with progress", %{conn: conn} do
      profile = profile_fixture()
      {:ok, view, _html} = live(conn, ~p"/")

      assert has_element?(view, "#profile-#{profile.id}", "Sample learner")
      assert has_element?(view, "#profile-#{profile.id}", "AI Engineer")
    end

    test "builds the path of a profile nobody has opened yet", %{conn: conn} do
      profile = profile_fixture()
      assert Planning.list_steps(profile) == []

      {:ok, view, _html} = live(conn, ~p"/")

      assert Planning.list_steps(profile) != []
      refute has_element?(view, "#profile-#{profile.id}", "0 of 0 steps")
    end
  end

  describe "form" do
    test "creates a profile with skills and builds the path", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/profiles/new")

      {:ok, show, html} =
        view
        |> form("#profile-form",
          profile: %{
            name: "Backend switcher",
            goal_kind: "role",
            goal_ref: "backend-python",
            daily_minutes: "30",
            skills: %{"0" => %{skill_id: "7", level: "expert", years: "8"}}
          }
        )
        |> render_submit()
        |> follow_redirect(conn)

      assert html =~ "Backend switcher"
      assert has_element?(show, "#gap-75")
      assert has_element?(show, "#next-step")
    end

    test "shows validation errors", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/profiles/new")

      html =
        view
        |> form("#profile-form", profile: %{name: "", goal_kind: "role"})
        |> render_change()

      assert html =~ "can&#39;t be blank"
    end
  end

  describe "profile page" do
    setup do
      profile = profile_fixture()
      %{profile: profile}
    end

    test "shows gap, path and the next step", %{conn: conn, profile: profile} do
      {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}")

      assert has_element?(view, "#gap-75", "Python")
      assert has_element?(view, "#next-step")
      assert has_element?(view, "#history", "First path")
    end

    test "logging a session moves progress and says so", %{conn: conn, profile: profile} do
      {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}")
      [step | _] = Planning.list_steps(profile)

      html = view |> element("#step-#{step.id} button", "Log a session") |> render_click()

      assert Planning.get_step!(profile, step.id).sessions_done == 1
      assert has_element?(view, "#next-step", "Session 2")
      assert html =~ "Session logged: Python, 1 of"
    end

    test "a finished step collapses and names what comes next", %{conn: conn, profile: profile} do
      {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}")
      [step, next | _] = Planning.list_steps(profile)
      assert has_element?(view, "#step-#{step.id}", "Try:")

      html = view |> element("#step-#{step.id} button", "Mark done") |> render_click()

      refute has_element?(view, "#step-#{step.id}", "Try:")
      assert has_element?(view, "#step-#{step.id} button", "Reopen")
      assert html =~ "Next up: #{Levelup.Skills.skill_name(next.skill_id)}"
    end

    test "suggested questions ask in one click and the box clears", %{
      conn: conn,
      profile: profile
    } do
      stub(Levelup.LLM.Mock, :complete, fn _, _ -> {:error, {:http, 503}} end)
      {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}")

      view |> element("button", "Why is Python first?") |> render_click()
      assert has_element?(view, "li", "Why is Python first?")

      view |> form("#ask-form", question: "Why RAG last?") |> render_submit()
      assert has_element?(view, "li", "Why RAG last?")
      assert has_element?(view, ~s(#question[value=""]))

      render_async(view, @async_timeout)
    end

    test "removing a skill from the gap updates the path and history", %{
      conn: conn,
      profile: profile
    } do
      {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}")

      view |> element("#gap-1319 button", "Remove") |> render_click()

      refute has_element?(view, "#gap-1319")
      assert has_element?(view, "#history", "Removed RAG")
      assert render(view) =~ "Put back RAG"
    end

    test "the advisor review falls back during a simulated outage", %{
      conn: conn,
      profile: profile
    } do
      {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}")

      view |> form("#fault-form", fault: "server_error") |> render_change()
      assert has_element?(view, "#advisor-status", "Simulated outage")

      view |> element("#review-button") |> render_click()
      assert render_async(view, @async_timeout) =~ "Built-in review"
      assert has_element?(view, "#review-fallback", "service had an error (503)")
    end

    test "the model picker switches the advisor's model", %{conn: conn, profile: profile} do
      {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}")
      assert has_element?(view, "#advisor-status", "Mock fast")

      view |> form("#model-form", model: "mock-smart") |> render_change()

      assert has_element?(view, "#advisor-status", "Mock smart")
      assert %{model: %{id: "mock-smart"}} = Gateway.status()
    end

    test "suggests another model when the current one keeps failing", %{
      conn: conn,
      profile: profile
    } do
      stub(Levelup.LLM.Mock, :complete, fn _, _ -> {:error, {:http, 500}} end)
      {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}")
      refute has_element?(view, "#switch-hint")

      Gateway.subscribe()

      for _ <- 1..2 do
        view |> element("#review-button") |> render_click()
        render_async(view, @async_timeout)
      end

      # The gateway records failures asynchronously and then broadcasts its
      # status; wait for that broadcast before checking what the page shows.
      assert_receive {:llm_status, %{failures: 2}}, @async_timeout
      assert has_element?(view, "#switch-hint", "Try another model, for example Mock smart")
    end

    test "the advisor review uses the model's notes", %{conn: conn, profile: profile} do
      [step | _] = profile |> Planning.ensure_path() |> elem(1)

      expect(Levelup.LLM.Mock, :complete, fn _, _ ->
        {:ok,
         Jason.encode!(%{
           summary: "Strong start.",
           steps: [
             %{skill_id: step.skill_id, focus: "Read the docs.", exercise: "Write a script."}
           ],
           skips: []
         })}
      end)

      {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}")
      view |> element("#review-button") |> render_click()

      html = render_async(view, @async_timeout)
      assert html =~ "Advisor review"
      assert html =~ "Strong start."
      assert has_element?(view, "#step-#{step.id}", "Written by the advisor")
    end

    test "asking about the order answers from the graph when the model is down", %{
      conn: conn,
      profile: profile
    } do
      :ok = Gateway.set_fault(:malformed_output)
      {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}")

      view |> form("#ask-form", question: "Why Python before LangChain?") |> render_submit()

      assert render_async(view, @async_timeout) =~ "LangChain builds on Python"
    end

    test "a free-text goal is mapped to skills", %{conn: conn, profile: profile} do
      {:ok, profile} =
        Profiles.update_profile(profile, %{
          "goal_kind" => "custom",
          "goal_text" => "A Docker and Kubernetes setup"
        })

      expect(Levelup.LLM.Mock, :complete, fn _, _ ->
        {:ok, ~s({"targets": [{"skill_id": 88, "level": "intermediate"}]})}
      end)

      {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}")

      assert render_async(view, @async_timeout) =~ "The advisor mapped your goal to skills."
      assert has_element?(view, "#gap-88", "Kubernetes")
    end
  end

  test "exports the path as Markdown", %{conn: conn} do
    profile = profile_fixture()
    {:ok, _} = Planning.ensure_path(profile)

    conn = get(conn, ~p"/profiles/#{profile}/export")
    assert response_content_type(conn, :markdown) =~ "text/markdown"
    assert response(conn, 200) =~ "# Sample learner"
  end
end
