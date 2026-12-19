defmodule SinghSabhaWeb.CalendarFeedController do
  use SinghSabhaWeb, :controller

  alias SinghSabha.Events
  alias SinghSabhaWeb.Helpers.{CalendarLinks, User}

  # How far back the subscription feed reaches; calendars keep their own history.
  @feed_lookback_days 90

  @doc "Subscribable feed of public, confirmed events."
  def feed(conn, _params) do
    since = DateTime.add(DateTime.utc_now(), -@feed_lookback_days, :day)

    events =
      :public
      |> Events.list_events()
      |> Enum.filter(&(DateTime.compare(&1.end, since) == :gt))

    send_ics(conn, events, "singh-sabha.ics", inline: true)
  end

  @doc "A single calendar event, for public events or staff."
  def event(conn, %{"id" => id}) do
    with {_, ""} <- Integer.parse(id),
         %{start: %DateTime{}} = event <- Events.get_event(id),
         true <- visible?(event, conn.assigns[:current_scope]) do
      send_ics(conn, [event], "event-#{event.id}.ics")
    else
      _ -> not_found(conn)
    end
  end

  @doc "A guest's own approved booking, found by its status token."
  def booking(conn, %{"token" => token}) do
    case Events.get_event_by_status_token(token) do
      %{denied_at: nil, start: %DateTime{}} = event ->
        send_ics(conn, [event], "booking-#{event.id}.ics",
          url_for: fn _ -> url(~p"/bookings/#{token}") end
        )

      _ ->
        not_found(conn)
    end
  end

  defp visible?(event, scope) do
    User.privileged?(scope) or (event.is_public and event.is_verified and event.is_deposit_paid)
  end

  defp send_ics(conn, events, filename, opts \\ []) do
    url_for = Keyword.get(opts, :url_for, fn event -> url(~p"/calendar/#{event.id}") end)
    disposition = if opts[:inline], do: "inline", else: "attachment"

    conn
    |> put_resp_content_type("text/calendar")
    |> put_resp_header("content-disposition", ~s(#{disposition}; filename="#{filename}"))
    |> send_resp(200, CalendarLinks.ics(events, url_for: url_for))
  end

  defp not_found(conn), do: conn |> put_status(:not_found) |> text("Not found")
end
