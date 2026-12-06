import Config

# Configure your database
#
# The MIX_TEST_PARTITION environment variable can be used
# to provide built-in test partitioning in CI environment.
# Run `mix help test` for more information.
config :levelup, Levelup.Repo,
  database: Path.expand("../levelup_test.db", __DIR__),
  pool_size: 5,
  pool: Ecto.Adapters.SQL.Sandbox,
  # Async tests write concurrently; SQLite allows one writer at a time, so
  # wait for the lock instead of failing with "Database busy" on slow CI runners.
  busy_timeout: 15_000

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :levelup, LevelupWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base:
    System.get_env("SECRET_KEY_BASE", Base.encode64(:crypto.strong_rand_bytes(48))),
  server: false

# Tests never call a real model: the provider is a Mox mock and the
# timings are shortened so failure paths run fast.
config :levelup, Levelup.LLM,
  provider: Levelup.LLM.Mock,
  timeout: 200,
  fault_timeout: 50,
  backoff_ms: 1,
  cooldown_ms: 100,
  max_attempts: 2,
  failure_threshold: 3

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Enable helpful, but potentially expensive runtime checks
config :phoenix_live_view,
  enable_expensive_runtime_checks: true
