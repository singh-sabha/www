defmodule SinghSabha.Turnstile do
  @moduledoc """
  Cloudflare Turnstile bot check for forms people can submit without an account
  (sign-up and signed-out event booking).

  Dev and test use Cloudflare's always-pass test keys; production reads
  `TURNSTILE_SITE_KEY` and `TURNSTILE_SECRET_KEY`.
  """
  require Logger

  @verify_url "https://challenges.cloudflare.com/turnstile/v0/siteverify"

  @doc "Name of the form field the widget's token is submitted in."
  def field, do: "cf-turnstile-response"

  def site_key, do: config(:site_key)

  @doc """
  Checks a token from the widget. Returns `:ok` or `{:error, message}` with a
  message fit to show the person.
  """
  def verify(token) when is_binary(token) and token != "" do
    opts =
      Keyword.merge(
        [
          form: [secret: config(:secret_key), response: token],
          retry: false,
          receive_timeout: 5_000
        ],
        Application.get_env(:singh_sabha, :turnstile_req_options, [])
      )

    case Req.post(@verify_url, opts) do
      {:ok, %Req.Response{status: 200, body: %{"success" => true}}} ->
        :ok

      {:ok, %Req.Response{body: body}} ->
        Logger.info("Turnstile rejected a token: #{inspect(body["error-codes"])}")
        {:error, "The verification expired or failed. Please try again."}

      {:error, reason} ->
        Logger.warning("Turnstile verification unavailable: #{inspect(reason)}")
        {:error, "We couldn't verify you right now. Please try again in a moment."}
    end
  end

  def verify(_), do: {:error, "Please complete the verification below."}

  @doc "Pulls the token out of submitted form params and verifies it."
  def verify_params(params), do: verify(params[field()])

  defp config(key), do: Application.fetch_env!(:singh_sabha, :turnstile)[key]
end
