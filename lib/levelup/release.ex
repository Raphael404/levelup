defmodule Levelup.Release do
  @moduledoc """
  Tasks for a release (Docker), where Mix isn't available. Run each in its
  own `eval` (see `rel/overlays/bin/start`):

      bin/levelup eval "Levelup.Release.migrate()"
      bin/levelup eval "Levelup.Release.seed()"
  """

  alias Levelup.Skills.Catalog

  @app :levelup

  @doc "Runs all pending migrations."
  @spec migrate() :: :ok
  def migrate do
    load_app()

    for repo <- Application.fetch_env!(@app, :ecto_repos) do
      {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :up, all: true))
    end

    :ok
  end

  @doc "Seeds the fictional demo profile (only into an empty database)."
  @spec seed() :: :ok
  def seed do
    load_app()
    seeds = Application.app_dir(@app, "priv/repo/seeds.exs")

    # The seeds need the repo and the skill catalog, not the whole app.
    {:ok, _, _} =
      Ecto.Migrator.with_repo(Levelup.Repo, fn _repo ->
        :ignore = Catalog.start_link()
        Code.eval_file(seeds)
      end)

    :ok
  end

  defp load_app do
    Application.ensure_all_started(:ssl)
    Application.load(@app)
  end
end
