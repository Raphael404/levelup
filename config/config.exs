# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
#
# This configuration file is loaded before any dependency and
# is restricted to this project.

# General application configuration
import Config

config :levelup,
  ecto_repos: [Levelup.Repo],
  generators: [timestamp_type: :utc_datetime]

# Configures the endpoint
config :levelup, LevelupWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: LevelupWeb.ErrorHTML, json: LevelupWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: Levelup.PubSub,
  live_view: [signing_salt: "9tHTpAsS"]

# Configure esbuild (the version is required)
config :esbuild,
  version: "0.17.11",
  levelup: [
    args:
      ~w(js/app.js --bundle --target=es2017 --outdir=../priv/static/assets --external:/fonts/* --external:/images/*),
    cd: Path.expand("../assets", __DIR__),
    env: %{"NODE_PATH" => Path.expand("../deps", __DIR__)}
  ]

# Configure tailwind (the version is required)
config :tailwind,
  version: "3.4.3",
  levelup: [
    args: ~w(
      --config=tailwind.config.js
      --input=css/app.css
      --output=../priv/static/assets/app.css
    ),
    cd: Path.expand("../assets", __DIR__)
  ]

# LLMs used by the advisor. API keys are read at runtime (config/runtime.exs)
# and never stored in the repo. Without any key the app runs on its
# deterministic engine. Models are {provider, id, label}; the advisor panel
# lists the ones whose provider is configured.
config :levelup, Levelup.LLM,
  providers: [anthropic: Levelup.LLM.Anthropic, openai: Levelup.LLM.OpenAI],
  models: [
    {:anthropic, "claude-haiku-5-5", "Claude Haiku 5.5 (fast)"},
    {:anthropic, "claude-sonnet-5-5", "Claude Sonnet 5.5"},
    {:anthropic, "claude-opus-5-5", "Claude Opus 5.5 (most capable)"},
    {:openai, "gpt-5-mini", "GPT-5 mini (fast)"},
    {:openai, "gpt-5", "GPT-5"},
    {:openai, "gpt-4.1-mini", "GPT-4.1 mini"}
  ],
  timeout: 20_000,
  max_attempts: 2,
  backoff_ms: 250,
  failure_threshold: 3,
  cooldown_ms: 30_000,
  fault_timeout: 1_500

# Configures Elixir's Logger
config :logger, :console,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
