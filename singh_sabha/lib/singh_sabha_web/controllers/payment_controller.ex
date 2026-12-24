defmodule SinghSabhaWeb.PaymentController do
  @moduledoc """
  Where Stripe Checkout sends people back to. Both outcomes land on the
  booking's status page, which always shows where the booking stands.
  """
  use SinghSabhaWeb, :controller

  alias SinghSabha.{Events, Payments}

  def success(conn, %{"event_id" => event_id} = params) do
    with %{} = event <- Events.get_event(event_id),
         {:ok, session} <- Payments.fetch_session(params["session_id"]),
         true <- Payments.paid_for?(session, event) do
      {:ok, _} = Payments.record_payment(event)

      conn
      |> put_flash(:success, "Deposit paid. Your booking is confirmed.")
      |> redirect(to: booking_path(event))
    else
      nil ->
        not_found(conn)

      _ ->
        event = Events.get_event(event_id)

        conn
        |> put_flash(
          :error,
          "We couldn't confirm your payment. If you were charged, email bookings@singhsabha.net with reference #{event.id}."
        )
        |> redirect(to: booking_path(event))
    end
  end

  def success(conn, _params), do: not_found(conn)

  # Backing out of checkout changes nothing: the date stays held.
  def cancel(conn, %{"event_id" => event_id}) do
    case Events.get_event(event_id) do
      nil ->
        not_found(conn)

      event ->
        conn
        |> put_flash(
          :info,
          "Payment not completed. Your date is still held; pay whenever you're ready."
        )
        |> redirect(to: booking_path(event))
    end
  end

  def cancel(conn, _params), do: not_found(conn)

  defp booking_path(%{status_token: token}) when is_binary(token), do: ~p"/bookings/#{token}"
  defp booking_path(event), do: ~p"/calendar/#{event.id}"

  defp not_found(conn) do
    conn
    |> put_flash(:error, "We couldn't find that booking. Check the link in your email.")
    |> redirect(to: ~p"/")
  end
end
