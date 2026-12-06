import Config

# config/runtime.exs is executed for all environments, including
# during releases. It is executed after compilation and before the
# system starts, so it is typically used to load production configuration
# and secrets from environment variables or elsewhere. Do not define
# any compile-time configuration in here, as it won't be applied.
# The block below contains prod specific runtime configuration.

# ## Using releases
#
# If you use `mix release`, you need to explicitly enable the server
# by passing the PHX_SERVER=true when you start it:
#
#     PHX_SERVER=true bin/levelup start
#
# Alternatively, you can use `mix phx.gen.release` to generate a `bin/server`
# script that automatically sets the env var above.
if System.get_env("PHX_SERVER") do
  config :levelup, LevelupWeb.Endpoint, server: true
end

if config_env() != :test do
  llm = Application.get_env(:levelup, Levelup.LLM, [])

  # Docker Compose passes unset variables as empty strings, and pasted keys
  # often carry spaces, newlines or quotes; trim them away.
  env = fn name ->
    case name |> System.get_env("") |> String.trim() |> String.trim(~s(")) |> String.trim("'") do
      "" -> nil
      value -> value
    end
  end

  default_provider =
    case env.("LEVELUP_LLM_PROVIDER") do
      "anthropic" -> :anthropic
      "openai" -> :openai
      _auto -> nil
    end

  config :levelup,
         Levelup.LLM,
         Keyword.merge(llm,
           anthropic_api_key: env.("ANTHROPIC_API_KEY"),
           anthropic_workspace_id: env.("ANTHROPIC_WORKSPACE_ID"),
           openai_api_key: env.("OPENAI_API_KEY"),
           openai_base_url: env.("OPENAI_BASE_URL"),
           default_provider: default_provider,
           default_model: env.("LEVELUP_LLM_MODEL")
         )
end

if config_env() == :prod do
  database_path =
    System.get_env("DATABASE_PATH") ||
      raise """
      environment variable DATABASE_PATH is missing.
      For example: /etc/levelup/levelup.db
      """

  config :levelup, Levelup.Repo,
    database: database_path,
    pool_size: String.to_integer(System.get_env("POOL_SIZE") || "5")

  # The secret key base is used to sign/encrypt cookies and other secrets.
  # A default value is used in config/dev.exs and config/test.exs but you
  # want to use a different value for prod and you most likely don't want
  # to check this value into version control, so we use an environment
  # variable instead.
  secret_key_base =
    System.get_env("SECRET_KEY_BASE") ||
      raise """
      environment variable SECRET_KEY_BASE is missing.
      You can generate one by calling: mix phx.gen.secret
      """

  host = System.get_env("PHX_HOST") || "example.com"
  port = String.to_integer(System.get_env("PORT") || "4000")

  config :levelup, LevelupWeb.Endpoint,
    # Behind a TLS proxy the defaults are right; the Docker setup serves plain
    # HTTP on localhost and sets PHX_URL_SCHEME=http, PHX_URL_PORT=4000.
    url: [
      host: host,
      port: String.to_integer(System.get_env("PHX_URL_PORT") || "443"),
      scheme: System.get_env("PHX_URL_SCHEME") || "https"
    ],
    http: [
      # Bind on all IPv4 interfaces. IPv6 ({0, 0, 0, 0, 0, 0, 0, 0}) fails with
      # :eafnosupport in containers and hosts without IPv6.
      ip: {0, 0, 0, 0},
      port: port
    ],
    secret_key_base: secret_key_base

  # ## SSL Support
  #
  # To get SSL working, you will need to add the `https` key
  # to your endpoint configuration:
  #
  #     config :levelup, LevelupWeb.Endpoint,
  #       https: [
  #         ...,
  #         port: 443,
  #         cipher_suite: :strong,
  #         keyfile: System.get_env("SOME_APP_SSL_KEY_PATH"),
  #         certfile: System.get_env("SOME_APP_SSL_CERT_PATH")
  #       ]
  #
  # The `cipher_suite` is set to `:strong` to support only the
  # latest and more secure SSL ciphers. This means old browsers
  # and clients may not be supported. You can set it to
  # `:compatible` for wider support.
  #
  # `:keyfile` and `:certfile` expect an absolute path to the key
  # and cert in disk or a relative path inside priv, for example
  # "priv/ssl/server.key". For all supported SSL configuration
  # options, see https://hexdocs.pm/plug/Plug.SSL.html#configure/1
  #
  # We also recommend setting `force_ssl` in your config/prod.exs,
  # ensuring no data is ever sent via http, always redirecting to https:
  #
  #     config :levelup, LevelupWeb.Endpoint,
  #       force_ssl: [hsts: true]
  #
  # Check `Plug.SSL` for all available options in `force_ssl`.
end
