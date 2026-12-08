defmodule LevelupWeb.HomeLive do
  @moduledoc "Lists learner profiles and their progress."

  use LevelupWeb, :live_view

  import LevelupWeb.PathComponents, only: [progress_meter: 1, skeleton: 1]

  alias Levelup.{Planning, Profiles}

  @impl true
  def mount(_params, _session, socket) do
    # Data loads once the live connection is up; the HTTP render shows skeletons.
    loading? = not connected?(socket)
    profiles = if loading?, do: [], else: list_profiles()

    {:ok, assign(socket, page_title: "Profiles", loading?: loading?, profiles: profiles)}
  end

  defp list_profiles do
    Enum.map(Profiles.list_profiles(), fn profile ->
      # A seeded or imported profile has no path until something builds it.
      steps =
        case Planning.ensure_path(profile) do
          {:ok, steps} -> steps
          {:error, _no_goal_or_invalid} -> []
        end

      goal = with {:ok, goal} <- Profiles.goal(profile), do: goal.name

      %{profile: profile, goal: goal, progress: Planning.progress(steps, profile.daily_minutes)}
    end)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <section class="max-w-2xl">
      <h1 class="font-display text-4xl font-bold leading-tight sm:text-5xl">
        From the skills you have to the skills you need.
      </h1>
      <p class="mt-4 text-lg text-slate">
        Tell Levelup what you know and where you want to go. You get the skills you're
        missing, in an order that respects what builds on what, cut into sessions that
        fit your day.
      </p>
      <.link
        navigate={~p"/profiles/new"}
        class={["mt-6 inline-block", LevelupWeb.PathComponents.action_class(:primary)]}
      >
        Create a profile
      </.link>
    </section>

    <section :if={@loading?} class="mt-12" aria-busy="true" id="profiles-skeleton">
      <.skeleton class="h-7 w-40" />
      <ul class="mt-4 grid gap-4 sm:grid-cols-2">
        <li :for={_ <- 1..2} class="space-y-3 rounded-xl border border-rule bg-white p-5">
          <.skeleton class="h-5 w-2/3" />
          <.skeleton class="h-3 w-1/3" />
          <.skeleton class="h-9 w-1/4" />
          <.skeleton class="h-2 w-full" />
        </li>
      </ul>
    </section>

    <section :if={@profiles != []} class="mt-12">
      <h2 class="font-display text-2xl font-bold">Your profiles</h2>
      <ul class="mt-4 grid gap-4 sm:grid-cols-2">
        <li :for={%{profile: profile, goal: goal, progress: progress} <- @profiles}>
          <.link
            navigate={~p"/profiles/#{profile}"}
            id={"profile-#{profile.id}"}
            class="block rounded-xl border border-rule bg-white p-5 hover:border-moss focus-visible:outline focus-visible:outline-2 focus-visible:outline-marker"
          >
            <p class="font-display text-lg font-bold">{profile.name}</p>
            <p class="mb-4 text-sm text-slate">{if goal == :error, do: "No goal yet", else: goal}</p>
            <.progress_meter progress={progress} />
          </.link>
        </li>
      </ul>
    </section>
    """
  end
end
