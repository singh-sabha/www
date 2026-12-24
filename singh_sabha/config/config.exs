# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
#
# This configuration file is loaded before any dependency and
# is restricted to this project.

# General application configuration
import Config

config :singh_sabha, :scopes,
  user: [
    default: true,
    module: SinghSabha.Accounts.Scope,
    assign_key: :current_scope,
    access_path: [:user, :id],
    schema_key: :user_id,
    schema_type: :id,
    schema_table: :users,
    test_data_fixture: SinghSabha.AccountsFixtures,
    test_setup_helper: :register_and_log_in_user
  ]

config :singh_sabha,
  timezone: "America/Vancouver",
  ecto_repos: [SinghSabha.Repo],
  generators: [timestamp_type: :utc_datetime, binary_id: true]

config :singh_sabha, Oban,
  engine: Oban.Engines.Basic,
  repo: SinghSabha.Repo,
  queues: [default: 10, posters: 5],
  plugins: [
    # 9 AM in Victoria (17:00 UTC in winter, 16:00 in summer)
    {Oban.Plugins.Cron, crontab: [{"0 17 * * *", SinghSabha.Workers.FormReminders}]}
  ]

# Configure the endpoint
config :singh_sabha, SinghSabhaWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: SinghSabhaWeb.ErrorHTML, json: SinghSabhaWeb.ErrorJSON],
    root_layout: [html: {SinghSabhaWeb.Layouts, :root}],
    layout: false
  ],
  pubsub_server: SinghSabha.PubSub,
  live_view: [signing_salt: "Du4NU1nw"]

# Configure the mailer
#
# By default it uses the "Local" adapter which stores the emails
# locally. You can see the emails in your browser, at "/dev/mailbox".
#
# For production it's recommended to configure a different adapter
# at the `config/runtime.exs`.
config :singh_sabha, SinghSabha.Mailer, adapter: Swoosh.Adapters.Local

# Cloudflare Turnstile test keys (always pass). Production overrides these in
# runtime.exs from TURNSTILE_SITE_KEY / TURNSTILE_SECRET_KEY.
config :singh_sabha, :turnstile,
  site_key: "1x00000000000000000000AA",
  secret_key: "1x0000000000000000000000000000000AA"

# Configure esbuild (the version is required)
config :esbuild,
  version: "0.25.4",
  singh_sabha: [
    args:
      ~w(js/app.js --bundle --target=es2022 --outdir=../priv/static/assets/js --external:/fonts/* --external:/images/* --alias:@=.),
    cd: Path.expand("../assets", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ]

# Configure tailwind (the version is required)
config :tailwind,
  version: "4.1.12",
  singh_sabha: [
    args: ~w(
      --input=assets/css/app.css
      --output=priv/static/assets/css/app.css
    ),
    cd: Path.expand("..", __DIR__)
  ]

# Configure Elixir's Logger
config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
