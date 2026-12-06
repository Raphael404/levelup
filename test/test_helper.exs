Mox.defmock(Levelup.LLM.Mock, for: Levelup.LLM)

ExUnit.start()
Ecto.Adapters.SQL.Sandbox.mode(Levelup.Repo, :manual)
