defmodule SinghSabhaWeb.UserLive.NotificationsTest do
  use SinghSabhaWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import SinghSabha.AccountsFixtures
  import SinghSabha.EventsFixtures

  alias SinghSabha.{Events, Repo}
  alias SinghSabha.Accounts.User
  alias SinghSabhaWeb.UserLive.Notifications

  defp booking(occasion, deposit) do
    {:ok, event} =
      Events.book_event(%{
        type: event_type_fixture(%{deposit: Decimal.new(deposit)}).id,
        requested: Date.add(Date.utc_today(), 30),
        occasion: occasion,
        registrant_full_name: "Test Guest",
        registrant_email: "guest@example.com",
        registrant_phone_number: "2505551234"
      })

    event
  end

  setup %{conn: conn} do
    admin = user_fixture() |> User.role_changeset(%{role: "admin"}) |> Repo.update!()

    pending = booking("Pending Path", "100")

    {:ok, awaiting} =
      "Awaiting Kirtan"
      |> booking("100")
      |> Events.update_event(%{
        start: DateTime.add(DateTime.utc_now(), 7, :day) |> DateTime.truncate(:second),
        end: DateTime.add(DateTime.utc_now(), 7 * 86_400 + 7200) |> DateTime.truncate(:second),
        is_verified: true
      })

    {:ok, denied} = "Denied Langar" |> booking("100") |> Events.deny_event("Hall is booked.")

    %{conn: log_in_user(conn, admin), pending: pending, awaiting: awaiting, denied: denied}
  end

  test "each tab lists its own bookings", %{conn: conn} = ctx do
    {:ok, view, html} = live(conn, ~p"/users/notifications")
    assert has_element?(view, "#requests-#{ctx.pending.id}")
    refute html =~ "Awaiting Kirtan"

    html = view |> element("#notification-tabs a", "Deposit due") |> render_click()
    assert_patch(view, ~p"/users/notifications?tab=awaiting")
    assert has_element?(view, "#awaiting-#{ctx.awaiting.id}")
    refute html =~ "Pending Path"

    view |> element("#notification-tabs a", "Denied") |> render_click()
    assert has_element?(view, "#denied-#{ctx.denied.id}", "Hall is booked.")
  end

  test "a request opens the review modal", %{conn: conn, pending: pending} do
    {:ok, view, _html} = live(conn, ~p"/users/notifications")
    view |> element("#requests-#{pending.id} a") |> render_click()
    assert_patch(view, ~p"/users/notifications/#{pending.id}")
    assert has_element?(view, "dialog.modal-open")
  end

  test "relative_time" do
    now = DateTime.utc_now()
    assert Notifications.relative_time(now) == "just now"
    assert Notifications.relative_time(DateTime.add(now, -3 * 3600)) == "3 hours ago"
    assert Notifications.relative_time(DateTime.add(now, -30 * 3600)) == "yesterday"
    assert Notifications.relative_time(DateTime.add(now, -5 * 86_400)) == "5 days ago"
  end
end
