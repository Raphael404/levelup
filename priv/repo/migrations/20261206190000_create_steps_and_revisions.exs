defmodule Levelup.Repo.Migrations.CreateStepsAndRevisions do
  use Ecto.Migration

  def change do
    create table(:steps) do
      add :profile_id, references(:profiles, on_delete: :delete_all), null: false
      add :skill_id, :integer, null: false
      add :position, :integer, null: false
      add :kind, :string, null: false
      add :reason, :string, null: false
      add :target_level, :string, null: false
      add :current_level, :string
      add :transfer_from, :integer
      add :estimate_minutes, :integer, null: false
      add :sessions, :integer, null: false
      add :sessions_done, :integer, null: false, default: 0
      add :status, :string, null: false, default: "pending"
      add :focus, :text
      add :exercise, :text
      add :content_source, :string, null: false, default: "engine"
      add :last_session_at, :utc_datetime
      add :completed_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create unique_index(:steps, [:profile_id, :skill_id])
    create index(:steps, [:profile_id, :position])

    create table(:path_revisions) do
      add :profile_id, references(:profiles, on_delete: :delete_all), null: false
      add :number, :integer, null: false
      add :reason, :string, null: false
      add :added, {:array, :integer}, null: false, default: []
      add :removed, {:array, :integer}, null: false, default: []
      add :moved, {:array, :integer}, null: false, default: []

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create unique_index(:path_revisions, [:profile_id, :number])
  end
end
