defmodule SinghSabhaWeb.Helpers.BookingStatus do
  @moduledoc "Where a booking stands, as shown to the person who made it."

  alias SinghSabha.{AnandKaraj, Payments}

  @doc "Returns `{label, colour, icon}`."
  def status(%{denied_at: %DateTime{}}), do: {"Not approved", :red, "hero-x-circle"}
  def status(%{is_verified: false}), do: {"Under review", :yellow, "hero-clock"}

  def status(event) when event.is_verified and not event.is_deposit_paid do
    cond do
      AnandKaraj.stage(event) == :upload -> {"Form due", :yellow, "hero-document-text"}
      AnandKaraj.stage(event) == :review -> {"Form being checked", :yellow, "hero-clock"}
      paid_or_free?(event) -> {"Confirmed", :green, "hero-check-circle"}
      true -> {"Deposit due", :yellow, "hero-currency-dollar"}
    end
  end

  def status(event) do
    if paid_or_free?(event),
      do: {"Confirmed", :green, "hero-check-circle"},
      else: {"Deposit due", :yellow, "hero-currency-dollar"}
  end

  @doc "Still waiting on someone: under review, or approved with the deposit due."
  def in_progress?(event), do: is_nil(event.denied_at) and not confirmed?(event)

  defp confirmed?(event), do: event.is_verified and paid_or_free?(event)

  # Anand Karaj families complete the booking form before paying.
  def awaiting_payment?(event),
    do:
      is_nil(event.denied_at) and event.is_verified and not paid_or_free?(event) and
        not AnandKaraj.form_due?(event)

  def paid_or_free?(event),
    do: event.is_deposit_paid or not Payments.deposit_required?(event)
end
