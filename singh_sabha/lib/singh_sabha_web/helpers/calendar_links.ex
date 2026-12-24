defmodule SinghSabhaWeb.Helpers.CalendarLinks do
  @moduledoc """
  "Add to calendar" support: Google Calendar links and iCalendar (.ics) files,
  for single events and the public subscription feed.

  Timed events are written in UTC. All-day events are stored as local midnight
  to 23:59, so they are written as local dates with an exclusive end date.
  """

  alias SinghSabhaWeb.Helpers.Timezone

  @location "Gurdwara Singh Sabha, 470 Cecelia Rd, Victoria, BC V8T 4T5"
  @calendar_name "Gurdwara Singh Sabha"

  def location, do: @location

  @doc "A link that opens Google Calendar with the event pre-filled."
  def google_url(event, details_url \\ nil) do
    query =
      URI.encode_query(%{
        "action" => "TEMPLATE",
        "text" => event.occasion,
        "dates" => google_dates(event),
        "details" => details(event, details_url),
        "location" => @location
      })

    "https://calendar.google.com/calendar/render?" <> query
  end

  defp google_dates(%{all_day: true} = event) do
    {start_date, end_date} = all_day_dates(event)
    "#{ics_date(start_date)}/#{ics_date(end_date)}"
  end

  defp google_dates(event), do: "#{ics_utc(event.start)}/#{ics_utc(event.end)}"

  @doc "An iCalendar document for one or more events."
  def ics(events, opts \\ []) do
    name = Keyword.get(opts, :name, @calendar_name)
    url_for = Keyword.get(opts, :url_for, fn _event -> nil end)
    now = ics_utc(DateTime.utc_now())

    lines =
      [
        "BEGIN:VCALENDAR",
        "VERSION:2.0",
        "PRODID:-//Gurdwara Singh Sabha//Calendar//EN",
        "CALSCALE:GREGORIAN",
        "METHOD:PUBLISH",
        "X-WR-CALNAME:#{escape(name)}",
        "X-WR-TIMEZONE:#{Timezone.local()}"
      ] ++
        Enum.flat_map(events, &vevent(&1, url_for.(&1), now)) ++
        ["END:VCALENDAR"]

    lines
    |> Enum.map(&fold/1)
    |> Enum.join("\r\n")
    |> Kernel.<>("\r\n")
  end

  defp vevent(event, url, now) do
    [
      "BEGIN:VEVENT",
      # Events from before UUID ids keep their old UID, so calendars that
      # subscribed to the feed update them instead of adding duplicates.
      "UID:event-#{event.old_id || event.id}@singhsabha.net",
      "DTSTAMP:#{now}"
    ] ++
      dtstart_dtend(event) ++
      [
        "SUMMARY:#{escape(event.occasion)}",
        "DESCRIPTION:#{escape(details(event, url))}",
        "LOCATION:#{escape(@location)}"
      ] ++
      if(url, do: ["URL:#{url}"], else: []) ++
      ["END:VEVENT"]
  end

  defp dtstart_dtend(%{all_day: true} = event) do
    {start_date, end_date} = all_day_dates(event)
    ["DTSTART;VALUE=DATE:#{ics_date(start_date)}", "DTEND;VALUE=DATE:#{ics_date(end_date)}"]
  end

  defp dtstart_dtend(event) do
    ["DTSTART:#{ics_utc(event.start)}", "DTEND:#{ics_utc(event.end)}"]
  end

  # Local start date, and the day after the local end date (exclusive end).
  defp all_day_dates(event) do
    start_date = event.start |> Timezone.utc_to_local() |> DateTime.to_date()
    end_date = event.end |> Timezone.utc_to_local() |> DateTime.to_date() |> Date.add(1)
    {start_date, end_date}
  end

  defp details(event, url) do
    [event.event_type && event.event_type.display_name, url]
    |> Enum.reject(&(&1 in [nil, ""]))
    |> Enum.join("\n")
  end

  defp ics_utc(%DateTime{} = datetime) do
    datetime
    |> DateTime.shift_zone!("Etc/UTC")
    |> Calendar.strftime("%Y%m%dT%H%M%SZ")
  end

  defp ics_date(%Date{} = date), do: Calendar.strftime(date, "%Y%m%d")

  defp escape(nil), do: ""

  defp escape(text) do
    text
    |> String.replace("\\", "\\\\")
    |> String.replace(";", "\\;")
    |> String.replace(",", "\\,")
    |> String.replace(~r/\r?\n/, "\\n")
  end

  # RFC 5545: lines longer than 75 octets continue on the next line after a space.
  defp fold(line) when byte_size(line) <= 75, do: line

  defp fold(line) do
    {head, rest} = split_at_bytes(line, 75)
    head <> "\r\n " <> fold_rest(rest)
  end

  defp fold_rest(rest) when byte_size(rest) <= 74, do: rest

  defp fold_rest(rest) do
    {head, tail} = split_at_bytes(rest, 74)
    head <> "\r\n " <> fold_rest(tail)
  end

  # Split on a character boundary at or before `bytes`, so UTF-8 stays intact.
  defp split_at_bytes(string, bytes) do
    string
    |> String.graphemes()
    |> Enum.reduce_while({"", 0}, fn g, {acc, size} ->
      if size + byte_size(g) > bytes,
        do: {:halt, {acc, size}},
        else: {:cont, {acc <> g, size + byte_size(g)}}
    end)
    |> then(fn {head, size} -> {head, binary_part(string, size, byte_size(string) - size)} end)
  end
end
