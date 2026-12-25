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
#     PHX_SERVER=true bin/singh_sabha start
#
# Alternatively, you can use `mix phx.gen.release` to generate a `bin/server`
# script that automatically sets the env var above.
# In dev, read the repo's .env so a plain `mix phx.server` has the API keys
# (Stripe, Resend, ...). Variables already set in the shell win.
if config_env() == :dev do
  env_file = Path.expand("../../.env", __DIR__)

  if File.exists?(env_file) do
    for line <- env_file |> File.read!() |> String.split("\n"),
        [_, key, value] <-
          [Regex.run(~r/^\s*(?:export\s+)?([A-Za-z_][A-Za-z0-9_]*)=(.*)$/, line)],
        System.get_env(key) in [nil, ""] do
      System.put_env(key, value |> String.trim() |> String.trim("\"") |> String.trim("'"))
    end
  end
end

if System.get_env("PHX_SERVER") do
  config :singh_sabha, SinghSabhaWeb.Endpoint, server: true
end

config :singh_sabha, SinghSabhaWeb.Endpoint,
  http: [port: String.to_integer(System.get_env("PORT", "4000"))]

config :elixir, :time_zone_database, Tzdata.TimeZoneDatabase

config :stripity_stripe,
  api_key: System.get_env("STRIPE_SECRET_KEY")

# Signing secret for the Stripe webhook at /stripe/webhook (whsec_...).
config :singh_sabha, stripe_webhook_secret: System.get_env("STRIPE_WEBHOOK_SECRET")

config :singh_sabha,
  youtube_api_key: System.get_env("YOUTUBE_API_KEY"),
  groq_qpi_key: System.get_env("GROQ_API_KEY"),
  groq_base_url: System.get_env("GROQ_BASE_URL")

if config_env() == :prod do
  config :singh_sabha, :turnstile,
    site_key: System.fetch_env!("TURNSTILE_SITE_KEY"),
    secret_key: System.fetch_env!("TURNSTILE_SECRET_KEY")

  database_url =
    System.get_env("DATABASE_URL") ||
      raise """
      environment variable DATABASE_URL is missing.
      For example: ecto://USER:PASS@HOST/DATABASE
      """

  maybe_ipv6 = if System.get_env("ECTO_IPV6") in ~w(true 1), do: [:inet6], else: []

  config :singh_sabha, SinghSabha.Repo,
    # ssl: true,
    url: database_url,
    pool_size: String.to_integer(System.get_env("POOL_SIZE") || "10"),
    # For machines with several cores, consider starting multiple pools of `pool_size`
    # pool_count: 4,
    socket_options: maybe_ipv6

  config :ex_aws,
    access_key_id: System.fetch_env!("BUCKET_ACCESS_KEY"),
    secret_access_key: System.fetch_env!("BUCKET_SECRET_KEY"),
    region: "us-east-1"

  config :ex_aws, :s3,
    scheme: "http://",
    host: System.fetch_env!("BUCKET_HOST"),
    port: String.to_integer(System.get_env("BUCKET_PORT", "8333"))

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

  config :singh_sabha, :dns_cluster_query, System.get_env("DNS_CLUSTER_QUERY")

  config :singh_sabha, SinghSabhaWeb.Endpoint,
    url: [host: host, port: 443, scheme: "https"],
    check_origin: ["https://singhsabha.net", "https://www.singhsabha.net"],
    http: [
      # Enable IPv6 and bind on all interfaces.
      # Set it to  {0, 0, 0, 0, 0, 0, 0, 1} for local network only access.
      # See the documentation on https://hexdocs.pm/bandit/Bandit.html#t:options/0
      # for details about using IPv6 vs IPv4 and loopback vs public addresses.
      ip: {0, 0, 0, 0, 0, 0, 0, 0}
    ],
    secret_key_base: secret_key_base

  config :singh_sabha, SinghSabha.Mailer,
    adapter: Resend.Swoosh.Adapter,
    api_key: System.get_env("RESEND_API_KEY")

  # ## SSL Support
  #
  # To get SSL working, you will need to add the `https` key
  # to your endpoint configuration:
  #
  #     config :singh_sabha, SinghSabhaWeb.Endpoint,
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
  #     config :singh_sabha, SinghSabhaWeb.Endpoint,
  #       force_ssl: [hsts: true]
  #
  # Check `Plug.SSL` for all available options in `force_ssl`.

  # ## Configuring the mailer
  #
  # In production you need to configure the mailer to use a different adapter.
  # Here is an example configuration for Mailgun:
  #
  #     config :singh_sabha, SinghSabha.Mailer,
  #       adapter: Swoosh.Adapters.Mailgun,
  #       api_key: System.get_env("MAILGUN_API_KEY"),
  #       domain: System.get_env("MAILGUN_DOMAIN")
  #
  # Most non-SMTP adapters require an API client. Swoosh supports Req, Hackney,
  # and Finch out-of-the-box. This configuration is typically done at
  # compile-time in your config/prod.exs:
  #
  #     config :swoosh, :api_client, Swoosh.ApiClient.Req
  #
  # See https://hexdocs.pm/swoosh/Swoosh.html#module-installation for details.
end
