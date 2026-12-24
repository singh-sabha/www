defmodule SinghSabhaWeb.EmailView do
  use Phoenix.View,
    root: "lib/singh_sabha_web/templates",
    namespace: SinghSabhaWeb

  alias SinghSabhaWeb.Helpers.Timezone

  @doc "Link to the guest's booking status page, or nil for events without one."
  def status_url(%{status_token: token}) when is_binary(token),
    do: SinghSabhaWeb.Endpoint.url() <> "/bookings/" <> token

  def status_url(_event), do: nil

  # Staff links: each email sent to admins and mods opens the thing to act on.
  @doc "The request's review screen in Notifications."
  def review_url(event), do: SinghSabhaWeb.Endpoint.url() <> "/users/notifications/" <> event.id

  @doc "The staff page for an Anand Karaj booking form."
  def staff_form_url(event), do: SinghSabhaWeb.Endpoint.url() <> "/users/anand-karaj/" <> event.id

  @doc "The event on the calendar."
  def event_url(event), do: SinghSabhaWeb.Endpoint.url() <> "/calendar/" <> event.id

  # Events are stored in UTC; emails always show the Gurdwara's local time.
  # Plain dates (e.g. an event's `requested` day) have no zone and pass through.
  defp local(%DateTime{} = datetime), do: Timezone.utc_to_local(datetime)
  defp local(other), do: other

  def format_date(date) do
    Calendar.strftime(local(date), "%B %-d, %Y")
  end

  def format_time(time) do
    Calendar.strftime(local(time), "%I:%M %p")
  end

  @doc "Time range for an event, or \"All day\"."
  def format_event_time(%{all_day: true}), do: "All day"

  def format_event_time(%{start: start, end: finish}),
    do: "#{format_time(start)} - #{format_time(finish)}"

  def format_date_range(start_date, end_date) do
    start_str = format_date(start_date)
    end_str = format_date(end_date)

    if start_str == end_str do
      start_str
    else
      "#{start_str} - #{end_str}"
    end
  end
end
