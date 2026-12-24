defmodule SinghSabha.Payments do
  import Ecto.Query, only: [from: 2]
  alias Stripe.Checkout.Session

  @doc """
  Whether booking this event's type takes a deposit. Types with a zero (or no)
  deposit, such as funerals, are confirmed on approval with no payment step.
  """
  def deposit_required?(%{event_type: %{deposit: %Decimal{} = deposit}}),
    do: Decimal.gt?(deposit, 0)

  def deposit_required?(_event), do: false

  def create_checkout_session(event) do
    base_url = SinghSabhaWeb.Endpoint.url()

    unit_amount_cents =
      event.event_type.deposit
      |> Decimal.mult(100)
      |> Decimal.to_integer()

    params = %{
      payment_method_types: [:card],
      mode: :payment,
      customer_email: event.registrant_email,
      metadata: %{
        event_id: to_string(event.id)
      },
      line_items: [
        %{
          price_data: %{
            currency: "cad",
            product_data: %{
              name: "#{event.event_type.display_name} Booking Deposit"
            },
            unit_amount: unit_amount_cents
          },
          quantity: 1
        }
      ],
      success_url:
        "#{base_url}/payment/success?session_id={CHECKOUT_SESSION_ID}&event_id=#{event.id}",
      cancel_url:
        "#{base_url}/payment/cancel?session_id={CHECKOUT_SESSION_ID}&event_id=#{event.id}"
    }

    Session.create(params)
  end

  @doc "Looks up a Checkout session with Stripe (swappable in tests)."
  def fetch_session(session_id) when is_binary(session_id),
    do: Application.get_env(:singh_sabha, :checkout_sessions, Session).retrieve(session_id)

  def fetch_session(_session_id), do: {:error, :invalid}

  @doc "Whether a Checkout session is a completed payment for this booking."
  def paid_for?(%{payment_status: "paid", metadata: metadata}, %{id: event_id}),
    do: (metadata["event_id"] || metadata[:event_id]) == to_string(event_id)

  def paid_for?(_session, _event), do: false

  @doc """
  Records a paid deposit and tells the family and staff. Safe to call more than
  once: the return page and Stripe's webhook can both report the same payment,
  and only the first one changes anything or sends email.
  """
  def record_payment(%{id: event_id}) do
    now = NaiveDateTime.utc_now(:second)

    {count, _} =
      SinghSabha.Repo.update_all(
        from(e in SinghSabha.Events.Event, where: e.id == ^event_id and not e.is_deposit_paid),
        set: [is_deposit_paid: true, updated_at: now]
      )

    event = SinghSabha.Events.get_event(event_id)

    if count == 1 and event do
      Phoenix.PubSub.broadcast(SinghSabha.PubSub, "events", {:event_updated, event})
      SinghSabha.Events.EventNotifier.deposit_paid(event)
      SinghSabha.Events.EventNotifier.deposit_received(event)
      {:ok, event}
    else
      {:ok, :already_paid}
    end
  end
end
