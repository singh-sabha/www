defmodule SinghSabhaWeb.UserLive.BookingsTest do
  use SinghSabhaWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import SinghSabha.AccountsFixtures
  import SinghSabha.EventsFixtures

  alias SinghSabha.Events

  defp booking_attrs(email, occasion) do
    %{
      "registrant_full_name" => "Test Person",
      "registrant_email" => email,
      "registrant_phone_number" => "2504752280",
      "type" => event_type_fixture().id,
      "requested" => Date.add(Date.utc_today(), 30),
      "occasion" => occasion
    }
  end

  test "requires sign-in", %{conn: conn} do
    assert {:error, {:redirect, %{to: "/users/log-in"}}} = live(conn, ~p"/users/bookings")
  end

  test "lists the user's bookings, including guest bookings made with their email",
       %{conn: conn} do
    user = user_fixture()
    other = user_fixture()

    {:ok, mine} = Events.book_event(booking_attrs(user.email, "Signed-in booking"), user)
    {:ok, _guest} = Events.book_event(booking_attrs(user.email, "Guest booking"))
    {:ok, _theirs} = Events.book_event(booking_attrs(other.email, "Someone else"), other)

    assert mine.user_id == user.id

    {:ok, view, html} = conn |> log_in_user(user) |> live(~p"/users/bookings")

    assert html =~ "Signed-in booking"
    assert html =~ "Guest booking"
    refute html =~ "Someone else"
    assert html =~ "Under review"
    assert has_element?(view, ~s|a[href="/bookings/#{mine.status_token}"]|)
  end

  test "staff-created events are tied to their creator" do
    user = user_fixture()
    event = event_fixture()
    assert is_nil(event.user_id)

    attrs = %{
      "type" => event.type,
      "start" => DateTime.add(DateTime.utc_now(), 2, :day),
      "end" => DateTime.add(DateTime.utc_now(), 2, :day) |> DateTime.add(1, :hour),
      "occasion" => "Staff event",
      "is_verified" => true,
      "is_deposit_paid" => true
    }

    {:ok, created} = Events.create_event(attrs, user)
    assert created.user_id == user.id
    assert [%{occasion: "Staff event"}] = Events.list_user_events(user)
  end

  test "shows an empty state", %{conn: conn} do
    {:ok, _view, html} = conn |> log_in_user(user_fixture()) |> live(~p"/users/bookings")
    assert html =~ "No upcoming bookings."
  end

  test "booking prefills the phone number from the user's last booking", %{conn: conn} do
    user = user_fixture()
    {:ok, _} = Events.book_event(booking_attrs(user.email, "Earlier booking"), user)

    {:ok, _view, html} = conn |> log_in_user(user) |> live(~p"/calendar/new")
    assert html =~ ~s|value="2504752280"|
  end

  test "regular users can't open notifications", %{conn: conn} do
    conn = log_in_user(conn, user_fixture())

    assert {:error, {:redirect, %{to: "/users/bookings", flash: %{"error" => _}}}} =
             live(conn, ~p"/users/notifications")

    {:ok, _view, html} = live(conn, ~p"/users/bookings")
    refute html =~ ~s|href="/users/notifications"|
  end

  test "staff are sent to notifications", %{conn: conn} do
    admin =
      user_fixture()
      |> SinghSabha.Accounts.User.role_changeset(%{role: "admin"})
      |> SinghSabha.Repo.update!()

    assert {:error, {:redirect, %{to: "/users/notifications"}}} =
             conn |> log_in_user(admin) |> live(~p"/users/bookings")
  end

  test "splits upcoming and past into tabs and shows ten at a time", %{conn: conn} do
    user = user_fixture()
    type = event_type_fixture()

    for n <- 1..12 do
      SinghSabha.Repo.insert!(%SinghSabha.Events.Event{
        occasion: "Past booking #{n}",
        type: type.id,
        requested: Date.add(Date.utc_today(), -n - 1),
        registrant_email: user.email,
        user_id: user.id
      })
    end

    {:ok, _} = Events.book_event(booking_attrs(user.email, "Next booking"), user)

    {:ok, view, html} = conn |> log_in_user(user) |> live(~p"/users/bookings")
    assert html =~ "Next booking"
    refute html =~ "Past booking 1<"

    view |> element("#booking-tabs a", "Past") |> render_click()
    assert_patch(view, ~p"/users/bookings?tab=past")
    assert view |> element("#past-events") |> render() =~ "Past booking 1<"
    assert has_element?(view, "#past-events li", "Past booking 10")
    refute has_element?(view, "#past-events li", "Past booking 11")

    view |> element("button", "Show more") |> render_click()
    assert has_element?(view, "#past-events li", "Past booking 12")
    refute has_element?(view, "button", "Show more")
  end

  test "a booking opened from My bookings links back to it", %{conn: conn} do
    user = user_fixture()

    {:ok, event} =
      SinghSabha.Events.book_event(%{
        type: SinghSabha.EventsFixtures.event_type_fixture().id,
        requested: Date.add(Date.utc_today(), 30),
        occasion: "Sehaj Path",
        registrant_full_name: "Test User",
        registrant_email: user.email,
        registrant_phone_number: "2505551234"
      })

    {:ok, view, _} = live(log_in_user(conn, user), ~p"/bookings/#{event.status_token}")
    assert has_element?(view, ~s|#booking-back[href="/users/bookings"]|)

    {:ok, guest_view, _} = live(build_conn(), ~p"/bookings/#{event.status_token}")
    refute has_element?(guest_view, "#booking-back")
  end
end
