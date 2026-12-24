import Config

# Only in tests, remove the complexity from the password hashing algorithm
config :bcrypt_elixir, :log_rounds, 1

# Configure your database
#
# The MIX_TEST_PARTITION environment variable can be used
# to provide built-in test partitioning in CI environment.
# Run `mix help test` for more information.
config :singh_sabha, SinghSabha.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "singh_sabha_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2

config :singh_sabha, Oban, testing: :manual

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :singh_sabha, SinghSabhaWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "qvobaq56OwM3WWdlC6Zmp1i3EXLqh92bEVQzdrInjHBgiSR1jCbZ6HCHUAv/R3EN",
  server: false

# In test we don't send emails
config :singh_sabha, SinghSabha.Mailer, adapter: Swoosh.Adapters.Test

# Disable swoosh api client as it is only required for production adapters
config :swoosh, :api_client, false

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Enable helpful, but potentially expensive runtime checks
config :phoenix_live_view,
  enable_expensive_runtime_checks: true

# Sort query params output of verified routes for robust url comparisons
config :phoenix,
  sort_verified_routes_query_params: true

# No clustering in tests
config :libcluster, topologies: []

# Don't call YouTube from tests
config :singh_sabha, poll_live_stream: false

# Gallery photos live in memory during tests, and the construction photos
# aren't imported on boot.
config :singh_sabha, storage: SinghSabha.Storage.Memory, import_gallery_seed: false

# Stub Cloudflare's siteverify endpoint in tests
config :singh_sabha, :turnstile_req_options, plug: {Req.Test, SinghSabha.Turnstile}

# Look up Stripe Checkout sessions from a stub instead of Stripe
config :singh_sabha, :checkout_sessions, SinghSabha.CheckoutSessionStub
