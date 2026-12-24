defmodule SinghSabhaWeb.StripeHandler do
  @moduledoc """
  Stripe's webhook: records a deposit as soon as Stripe confirms the payment,
  even if the family closes the tab before coming back to the site.
  """
  @behaviour Stripe.WebhookHandler

  require Logger
  alias SinghSabha.{Events, Payments}

  @impl true
  def handle_event(%Stripe.Event{type: type, data: %{object: session}})
      when type in ["checkout.session.completed", "checkout.session.async_payment_succeeded"] do
    event_id = (session.metadata || %{})["event_id"]

    with %{} = event <- event_id && Events.get_event(event_id),
         true <- Payments.paid_for?(session, event) do
      {:ok, _} = Payments.record_payment(event)
      :ok
    else
      _ ->
        Logger.warning("Stripe webhook: no paid booking for checkout session #{session.id}")
        :ok
    end
  end

  def handle_event(_event), do: :ok
end
