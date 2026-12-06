# Seeds a fictional demo profile. Run with `mix run priv/repo/seeds.exs`
# (also part of `mix setup`). Safe to run twice.

alias Levelup.Profiles

if Profiles.list_profiles() == [] do
  {:ok, _profile} =
    Profiles.create_profile(%{
      "name" => "Demo: frontend lead to AI engineer",
      "goal_kind" => "role",
      "goal_ref" => "ai-engineer",
      "daily_minutes" => 30,
      "skills" => %{
        "0" => %{"skill_id" => 7, "level" => "expert", "years" => 9},
        "1" => %{"skill_id" => 26, "level" => "expert", "years" => 7},
        "2" => %{"skill_id" => 9, "level" => "expert", "years" => 8},
        "3" => %{"skill_id" => 33, "level" => "advanced", "years" => 5},
        "4" => %{"skill_id" => 22, "level" => "advanced", "years" => 9},
        "5" => %{"skill_id" => 233, "level" => "advanced", "years" => 9},
        "6" => %{"skill_id" => 559, "level" => "intermediate", "years" => 2}
      }
    })
end
