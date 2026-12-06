defmodule Levelup.Repo.Migrations.CreateProfiles do
  use Ecto.Migration

  def change do
    create table(:profiles) do
      add :name, :string, null: false
      add :goal_kind, :string, null: false
      add :goal_ref, :string
      add :goal_text, :string
      add :custom_targets, :map, default: "[]"
      add :daily_minutes, :integer, null: false, default: 20

      timestamps(type: :utc_datetime)
    end

    create table(:profile_skills) do
      add :profile_id, references(:profiles, on_delete: :delete_all), null: false
      add :skill_id, :integer, null: false
      add :level, :string, null: false
      add :years, :integer, null: false, default: 0

      timestamps(type: :utc_datetime)
    end

    create unique_index(:profile_skills, [:profile_id, :skill_id])

    create table(:gap_adjustments) do
      add :profile_id, references(:profiles, on_delete: :delete_all), null: false
      add :skill_id, :integer, null: false
      add :action, :string, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:gap_adjustments, [:profile_id, :skill_id])
  end
end
