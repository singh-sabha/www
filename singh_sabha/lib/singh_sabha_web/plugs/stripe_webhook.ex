defmodule SinghSabhaWeb.Plugs.StripeWebhook do
  @moduledoc """
  Verifies and handles Stripe webhooks at /stripe/webhook. It has to run before
  Plug.Parsers, because the signature is checked against the raw body. Until a
  signing secret is configured the endpoint answers 503 and does nothing.
  """
  @behaviour Plug
  import Plug.Conn

  @path ["stripe", "webhook"]

  @impl true
  def init(opts), do: Stripe.WebhookPlug.init([at: "/stripe/webhook"] ++ opts)

  @impl true
  def call(%Plug.Conn{method: "POST", path_info: @path} = conn, opts) do
    case Application.get_env(:singh_sabha, :stripe_webhook_secret) do
      secret when is_binary(secret) and secret != "" ->
        Stripe.WebhookPlug.call(conn, Map.put(opts, :secret, secret))

      _ ->
        conn |> send_resp(503, "Stripe webhook not configured.") |> halt()
    end
  end

  def call(conn, _opts), do: conn
end
