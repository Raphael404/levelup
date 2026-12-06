defmodule LevelupWeb.ProfileLive.Form do
  @moduledoc "Creates and edits a profile: skills, goal and daily time."

  use LevelupWeb, :live_view

  alias Levelup.{Planning, Profiles, Skills}
  alias Levelup.Profiles.Profile
  alias Levelup.Skills.Level

  @impl true
  def mount(params, _session, socket) do
    {:ok,
     socket
     |> assign(
       skill_options: Enum.map(Skills.list_skills(), &{&1.name, &1.id}),
       role_options: goal_options(:role),
       project_options: goal_options(:project),
       level_options: Enum.map(Level.all(), &{Level.label(&1), &1})
     )
     |> apply_action(socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :new, _params) do
    profile = %Profile{skills: [], goal_kind: :role, daily_minutes: 20}
    # Start with one empty skill row so the form shows what it expects.
    changeset = Profiles.change_profile(profile, %{"skills" => %{"0" => %{"years" => "1"}}})

    assign(socket,
      page_title: "New profile",
      profile: profile,
      form: to_form(changeset)
    )
  end

  defp apply_action(socket, :edit, %{"id" => id}) do
    profile = Profiles.get_profile!(id)

    assign(socket,
      page_title: "Edit profile",
      profile: profile,
      form: to_form(Profiles.change_profile(profile))
    )
  end

  @impl true
  def handle_event("validate", %{"profile" => params}, socket) do
    changeset = Profiles.change_profile(socket.assigns.profile, params)
    {:noreply, assign(socket, form: to_form(changeset, action: :validate))}
  end

  def handle_event("save", %{"profile" => params}, socket),
    do: save(socket, socket.assigns.live_action, params)

  defp save(socket, :new, params) do
    case Profiles.create_profile(params) do
      {:ok, profile} -> after_save(socket, profile, "First path", "Profile created.")
      {:error, changeset} -> {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  defp save(socket, :edit, params) do
    case Profiles.update_profile(socket.assigns.profile, params) do
      {:ok, profile} -> after_save(socket, profile, "Profile edited", "Profile saved.")
      {:error, changeset} -> {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  # A custom goal without skills yet is mapped on the profile page, where the
  # advisor's progress is visible; every other goal gets its path right away.
  defp after_save(socket, profile, reason, message) do
    _ = Planning.replan(profile, reason)
    {:noreply, socket |> put_flash(:info, message) |> push_navigate(to: ~p"/profiles/#{profile}")}
  end

  defp goal_options(kind), do: Enum.map(Skills.list_goals(kind), &{&1.name, &1.id})

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-3xl">
      <h1 class="font-display text-3xl font-bold">{@page_title}</h1>
      <p class="mt-2 text-slate">
        What you know today and where you want to go. You can change all of it later;
        your path keeps its progress.
      </p>

      <.simple_form for={@form} id="profile-form" phx-change="validate" phx-submit="save">
        <fieldset class="rounded-xl border border-rule bg-white p-5">
          <legend class="px-1 font-display text-lg font-bold">Profile</legend>
          <.input
            field={@form[:name]}
            label="Profile name"
            placeholder="For example: Frontend to AI engineering"
          />
        </fieldset>

        <fieldset class="space-y-4 rounded-xl border border-rule bg-white p-5">
          <legend class="px-1 font-display text-lg font-bold">Where you want to go</legend>
          <.input
            field={@form[:goal_kind]}
            type="select"
            label="Kind of goal"
            options={[
              {"A role", :role},
              {"A project", :project},
              {"A new stack", :stack},
              {"In my own words", :custom}
            ]}
          />
          <%= case to_string(@form[:goal_kind].value) do %>
            <% "role" -> %>
              <.input
                field={@form[:goal_ref]}
                type="select"
                label="Role"
                prompt="Pick a role"
                options={@role_options}
              />
            <% "project" -> %>
              <.input
                field={@form[:goal_ref]}
                type="select"
                label="Project"
                prompt="Pick a project"
                options={@project_options}
              />
            <% "stack" -> %>
              <.input
                field={@form[:goal_ref]}
                type="select"
                label="Stack"
                prompt="Pick a skill"
                options={@skill_options}
              />
            <% "custom" -> %>
              <.input
                field={@form[:goal_text]}
                type="textarea"
                label="Describe your goal"
                placeholder="For example: build a chatbot that answers questions about our docs"
              />
              <p class="text-sm text-slate">
                The advisor maps your words to skills. Without it, Levelup matches skill names.
              </p>
            <% _ -> %>
          <% end %>
          <.input
            field={@form[:daily_minutes]}
            type="select"
            label="Time per day"
            options={[
              {"15 minutes", 15},
              {"20 minutes", 20},
              {"30 minutes", 30},
              {"45 minutes", 45},
              {"1 hour", 60},
              {"2 hours", 120}
            ]}
          />
        </fieldset>

        <fieldset class="rounded-xl border border-rule bg-white p-5">
          <legend class="px-1 font-display text-lg font-bold">What you already know</legend>
          <p
            :for={msg <- Enum.map(@form[:skills].errors, &translate_error/1)}
            class="text-sm text-alert"
          >
            {msg}
          </p>

          <.inputs_for :let={skill} field={@form[:skills]}>
            <div
              class="grid grid-cols-12 items-end gap-3 border-b border-rule py-3 last:border-0"
              id={"skill-row-#{skill.index}"}
            >
              <input type="hidden" name="profile[skills_sort][]" value={skill.index} />
              <div class="col-span-12 sm:col-span-5">
                <.input
                  field={skill[:skill_id]}
                  type="select"
                  label="Skill"
                  prompt="Pick a skill"
                  options={@skill_options}
                />
              </div>
              <div class="col-span-6 sm:col-span-3">
                <.input field={skill[:level]} type="select" label="Level" options={@level_options} />
              </div>
              <div class="col-span-4 sm:col-span-3">
                <.input field={skill[:years]} type="number" label="Years" min="0" max="50" />
              </div>
              <label class="col-span-2 sm:col-span-1 mb-2 flex cursor-pointer justify-end text-slate hover:text-alert">
                <input
                  type="checkbox"
                  name="profile[skills_drop][]"
                  value={skill.index}
                  class="hidden"
                />
                <.icon name="hero-x-mark" class="h-5 w-5" />
                <span class="sr-only">Remove this skill</span>
              </label>
            </div>
          </.inputs_for>
          <input type="hidden" name="profile[skills_drop][]" />

          <button
            type="button"
            name="profile[skills_sort][]"
            value="new"
            phx-click={JS.dispatch("change")}
            class="mt-4 text-sm font-semibold text-moss hover:underline"
          >
            Add a skill
          </button>
        </fieldset>

        <:actions>
          <.button phx-disable-with="Saving…">Save and build my path</.button>
          <.link
            navigate={if @profile.id, do: ~p"/profiles/#{@profile}", else: ~p"/"}
            class="text-sm font-semibold text-slate hover:text-ink"
          >
            Cancel
          </.link>
        </:actions>
      </.simple_form>
    </div>
    """
  end
end
