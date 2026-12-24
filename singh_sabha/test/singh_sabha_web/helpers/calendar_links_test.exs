defmodule SinghSabhaWeb.Helpers.CalendarLinksTest do
  use ExUnit.Case, async: true

  alias SinghSabha.Events.{Event, EventType}
  alias SinghSabhaWeb.Helpers.{CalendarLinks, Timezone}

  defp event(attrs \\ %{}) do
    struct!(
      %Event{
        id: "019fa02f-7e98-7940-8ec3-f02af5bde69a",
        occasion: "Kirtan, Langar; and more",
        event_type: %EventType{display_name: "Sukhmani Sahib Path"},
        start: ~U[2027-01-03 18:00:00Z],
        end: ~U[2027-01-03 21:00:00Z],
        all_day: false
      },
      attrs
    )
  end

  test "ics writes a timed event in UTC with escaped text" do
    ics = CalendarLinks.ics([event()], url_for: fn _ -> "https://example.com/calendar/7" end)

    assert ics =~ "BEGIN:VCALENDAR\r\n"
    assert ics =~ "UID:event-019fa02f-7e98-7940-8ec3-f02af5bde69a@singhsabha.net"

    assert CalendarLinks.ics([event(%{old_id: 7})], url_for: fn _ -> "" end) =~
             "UID:event-7@singhsabha.net"

    assert ics =~ "DTSTART:20270103T180000Z"
    assert ics =~ "DTEND:20270103T210000Z"
    assert ics =~ "SUMMARY:Kirtan\\, Langar\\; and more"
    assert ics =~ "URL:https://example.com/calendar/7"
    assert String.ends_with?(ics, "END:VCALENDAR\r\n")
  end

  test "ics writes an all-day event as local dates with an exclusive end" do
    {:ok, start} = Timezone.local_to_utc("2027-01-01T00:00")
    {:ok, finish} = Timezone.local_to_utc("2027-01-03T23:59")
    ics = CalendarLinks.ics([event(%{all_day: true, start: start, end: finish})])

    assert ics =~ "DTSTART;VALUE=DATE:20270101"
    assert ics =~ "DTEND;VALUE=DATE:20270104"
  end

  test "ics folds lines longer than 75 bytes" do
    ics = CalendarLinks.ics([event(%{occasion: String.duplicate("Akhand Path ", 12)})])

    assert ics |> String.split("\r\n") |> Enum.all?(&(byte_size(&1) <= 75))
    assert ics =~ "\r\n "
  end

  test "google_url pre-fills the event" do
    url = CalendarLinks.google_url(event(), "https://example.com/calendar/7")
    query = url |> URI.parse() |> Map.fetch!(:query) |> URI.decode_query()

    assert query["action"] == "TEMPLATE"
    assert query["text"] == "Kirtan, Langar; and more"
    assert query["dates"] == "20270103T180000Z/20270103T210000Z"
    assert query["details"] =~ "https://example.com/calendar/7"
  end
end
