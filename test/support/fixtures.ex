defmodule Levelup.Fixtures do
  @moduledoc """
  Test data builders. All data is fictional.
  """

  alias Levelup.Profiles

  # Skill ids from priv/data/skills.json
  @javascript 7
  @typescript 26
  @react 9
  @node 33

  @doc "A frontend developer aiming to become an AI Engineer."
  def profile_fixture(attrs \\ %{}) do
    {:ok, profile} =
      attrs
      |> Enum.into(%{
        "name" => "Sample learner",
        "goal_kind" => "role",
        "goal_ref" => "ai-engineer",
        "daily_minutes" => 20,
        "skills" => %{
          "0" => %{"skill_id" => @javascript, "level" => "expert", "years" => 9},
          "1" => %{"skill_id" => @typescript, "level" => "advanced", "years" => 6},
          "2" => %{"skill_id" => @react, "level" => "expert", "years" => 7},
          "3" => %{"skill_id" => @node, "level" => "intermediate", "years" => 4}
        }
      })
      |> Profiles.create_profile()

    profile
  end
end
