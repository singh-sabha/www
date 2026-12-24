defmodule SinghSabhaWeb.BookingLiveTest do
  use SinghSabhaWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import Swoosh.TestAssertions
  import SinghSabha.AccountsFixtures
  import SinghSabha.EventsFixtures

  alias SinghSabha.{Events, Repo}
  alias SinghSabha.Accounts.User
  alias SinghSabha.Events.EventNotifier

  defp booking(attrs \\ %{}) do
    {:ok, event} =
      %{
        type: event_type_fixture(%{deposit: Decimal.new("100.00")}).id,
        requested: Date.add(Date.utc_today(), 30),
        occasion: "Sehaj Path for Grandpa",
        registrant_full_name: "Test Guest",
        registrant_email: "guest@example.com",
        registrant_phone_number: "2505551234"
      }
      |> Map.merge(attrs)
      |> Events.book_event()

    event
  end

  describe "booking status tokens" do
    test "guest bookings get a unique token" do
      a = booking()
      b = booking()

      assert is_binary(a.status_token) and byte_size(a.status_token) >= 24
      refute a.status_token == b.status_token
    end
  end

  describe "status page" do
    test "shows a pending request", %{conn: conn} do
      event = booking()
      {:ok, _view, html} = live(conn, ~p"/bookings/#{event.status_token}")

      assert html =~ "Sehaj Path for Grandpa"
      assert html =~ "Under review"
      refute html =~ "Pay deposit"
    end

    test "offers payment once approved, and calendar links once confirmed", %{conn: conn} do
      event = booking()

      {:ok, approved} =
        Events.update_event(event, %{
          start: ~U[2027-05-01 17:00:00Z],
          end: ~U[2027-05-01 19:00:00Z],
          is_verified: true
        })

      {:ok, _view, html} = live(conn, ~p"/bookings/#{event.status_token}")

      assert html =~ "Deposit due"
      assert html =~ "Pay deposit"
      refute html =~ "Add to Google Calendar"

      {:ok, _} = Events.update_event(approved, %{is_deposit_paid: true})
      {:ok, _view, html} = live(conn, ~p"/bookings/#{event.status_token}")

      assert html =~ "Add to Google Calendar"
      assert html =~ ~p"/bookings/#{event.status_token}/event.ics"
    end

    test "shows a denied request with its reason", %{conn: conn} do
      event = booking()
      {:ok, _} = Events.deny_event(event, "The hall is booked that weekend.")

      {:ok, _view, html} = live(conn, ~p"/bookings/#{event.status_token}")

      assert html =~ "Not approved"
      assert html =~ "The hall is booked that weekend."
      refute html =~ "Pay deposit"
    end

    test "redirects for an unknown token", %{conn: conn} do
      assert {:error, {:live_redirect, %{to: "/"}}} = live(conn, ~p"/bookings/nope")
    end
  end

  describe "zero-deposit bookings" do
    test "are confirmed on approval with no payment step", %{conn: conn} do
      event = booking(%{type: event_type_fixture(%{deposit: Decimal.new("0")}).id})

      {:ok, approved} =
        Events.update_event(event, %{
          start: ~U[2027-05-01 17:00:00Z],
          end: ~U[2027-05-01 19:00:00Z],
          is_verified: true
        })

      assert {:ok, _} = EventNotifier.event_approved(approved)

      assert_email_sent(fn email ->
        assert email.subject =~ "Event confirmed"
        refute email.html_body =~ "Complete Payment"
        true
      end)

      {:ok, _view, html} = live(conn, ~p"/bookings/#{event.status_token}")
      assert html =~ "Confirmed"
      refute html =~ "Pay deposit"
    end
  end

  describe "denying" do
    test "keeps the request out of the pending list and calendar lookups" do
      event = booking()
      assert Enum.any?(Events.list_events(:pending), &(&1.id == event.id))

      {:ok, denied} = Events.deny_event(event, "  ")

      assert denied.denied_at
      assert denied.denial_reason == nil
      refute Enum.any?(Events.list_events(:pending), &(&1.id == event.id))
      assert Events.get_event(event.id) == nil
      assert Events.get_event_by_status_token(event.status_token).id == event.id
    end

    test "emails the reason and the status page link" do
      {:ok, denied} = booking() |> Events.deny_event("Try the following Saturday.")
      EventNotifier.event_denied(denied)

      assert_email_sent(fn email ->
        assert email.html_body =~ "Try the following Saturday."
        assert email.html_body =~ "/bookings/#{denied.status_token}"
      end)
    end
  end

  describe "calendar files" do
    defp confirmed_event(attrs) do
      event_fixture(
        Map.merge(%{is_verified: true, is_deposit_paid: true, is_public: true}, attrs)
      )
    end

    test "the feed lists public confirmed events only", %{conn: conn} do
      public = confirmed_event(%{occasion: "Public Kirtan"})
      _private = confirmed_event(%{occasion: "Private Path", is_public: false})

      conn = get(conn, ~p"/calendar/feed.ics")

      body = response(conn, 200)
      assert get_resp_header(conn, "content-type") |> hd() =~ "text/calendar"
      assert body =~ "UID:event-#{public.id}@singhsabha.net"
      refute body =~ "Private Path"
    end

    test "a private event's file is only for staff", %{conn: conn} do
      event = confirmed_event(%{is_public: false})

      assert conn |> get(~p"/calendar/#{event.id}/event.ics") |> response(404)

      admin = user_fixture() |> User.role_changeset(%{role: "admin"}) |> Repo.update!()

      body =
        conn
        |> log_in_user(admin)
        |> get(~p"/calendar/#{event.id}/event.ics")
        |> response(200)

      assert body =~ "UID:event-#{event.id}@singhsabha.net"
    end

    test "a guest can download their approved booking", %{conn: conn} do
      event = booking()
      assert conn |> get(~p"/bookings/#{event.status_token}/event.ics") |> response(404)

      {:ok, _} =
        Events.update_event(event, %{
          start: ~U[2027-05-01 17:00:00Z],
          end: ~U[2027-05-01 19:00:00Z],
          is_verified: true
        })

      body = conn |> get(~p"/bookings/#{event.status_token}/event.ics") |> response(200)
      assert body =~ "SUMMARY:Sehaj Path for Grandpa"
    end
  end
end
