defmodule SinghSabhaWeb.Helpers.BookingStatus do
  @moduledoc "Where a booking stands, as shown to the person who made it."

  alias SinghSabha.Payments

  @doc "Returns `{label, colour, icon}`."
  def status(%{denied_at: %DateTime{}}), do: {"Not approved", :red, "hero-x-circle"}
  def status(%{is_verified: false}), do: {"Under review", :yellow, "hero-clock"}

  def status(event) do
    if paid_or_free?(event),
      do: {"Confirmed", :green, "hero-check-circle"},
      else: {"Deposit due", :yellow, "hero-currency-dollar"}
  end

  @doc "Still waiting on someone: under review, or approved with the deposit due."
  def in_progress?(event), do: is_nil(event.denied_at) and not confirmed?(event)

  defp confirmed?(event), do: event.is_verified and paid_or_free?(event)

  def awaiting_payment?(event),
    do: is_nil(event.denied_at) and event.is_verified and not paid_or_free?(event)

  def paid_or_free?(event),
    do: event.is_deposit_paid or not Payments.deposit_required?(event)
end
