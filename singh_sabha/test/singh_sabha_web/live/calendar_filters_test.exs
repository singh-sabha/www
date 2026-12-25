defmodule SinghSabhaWeb.CalendarFiltersTest do
  use SinghSabhaWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import SinghSabha.AccountsFixtures
  import SinghSabha.EventsFixtures

  alias SinghSabha.{Events, Repo}
  alias SinghSabha.Accounts.User

  @start ~U[2027-03-10 18:00:00Z]

  setup do
    type = event_type_fixture(%{is_requestable: true})

    other_type =
      event_type_fixture(%{
        display_name: "Langar #{System.unique_integer()}",
        is_requestable: true
      })

    %{type: type, other_type: other_type}
  end

  defp event(type, occasion, attrs) do
    event =
      event_fixture(%{
        type: type.id,
        occasion: occasion,
        start: @start,
        end: DateTime.add(@start, 1, :hour)
      })

    {:ok, event} =
      Events.update_event(event, Map.new(attrs) |> Map.drop([:user, :registrant_full_name]))

    # Owner and family name are set by the booking flow, not the staff changeset.
    event
    |> Ecto.Changeset.change(
      user_id: attrs[:user] && attrs[:user].id,
      registrant_full_name: attrs[:registrant_full_name]
    )
    |> Repo.update!()
  end

  defp confirmed(type, occasion, extra \\ []),
    do:
      event(type, occasion, [is_verified: true, is_deposit_paid: true, is_public: true] ++ extra)

  defp staff(role), do: user_fixture() |> User.role_changeset(%{role: role}) |> Repo.update!()

  defp calendar(conn, query), do: live(conn, "/calendar?view=month&date=2027-03-10&" <> query)

  test "event type filter narrows what a visitor sees", %{
    conn: conn,
    type: type,
    other_type: other
  } do
    confirmed(type, "Morning path")
    confirmed(other, "Langar seva")

    {:ok, _view, html} = calendar(conn, "type=#{type.id}")

    assert html =~ "Morning path"
    refute html =~ "Langar seva"
  end

  test "visitors can't see private or unconfirmed events through filters", %{
    conn: conn,
    type: type
  } do
    event(type, "Unpaid booking", is_verified: true, is_deposit_paid: false, is_public: true)
    event(type, "Private family", is_verified: true, is_deposit_paid: true, is_public: false)

    {:ok, view, html} = calendar(conn, "status=awaiting&host=mine")

    refute html =~ "Unpaid booking"
    refute html =~ "Private family"
    refute has_element?(view, "#calendar-filter-dot")
    refute has_element?(view, "#calendar-filter-form input[name='filters[host]']")
    refute has_element?(view, "#calendar-filter-form input[name='filters[status][]']")
  end

  test "only my bookings shows a user's own private bookings and nobody else's",
       %{conn: conn, type: type} do
    user = user_fixture()
    someone = user_fixture()

    event(type, "My private path",
      is_verified: true,
      is_deposit_paid: true,
      is_public: false,
      user: user
    )

    event(type, "Their private path",
      is_verified: true,
      is_deposit_paid: true,
      is_public: false,
      user: someone
    )

    confirmed(type, "Public programme")

    conn = log_in_user(conn, user)

    {:ok, _view, html} = calendar(conn, "")
    refute html =~ "My private path"

    {:ok, view, html} = calendar(conn, "host=mine")
    assert html =~ "My private path"
    refute html =~ "Their private path"
    refute html =~ "Public programme"
    assert has_element?(view, "#calendar-filter-dot")
  end

  test "a user can open their own private booking but not someone else's",
       %{conn: conn, type: type} do
    user = user_fixture()

    mine =
      event(type, "Mine", is_verified: true, is_deposit_paid: true, is_public: false, user: user)

    theirs =
      event(type, "Theirs",
        is_verified: true,
        is_deposit_paid: true,
        is_public: false,
        user: user_fixture()
      )

    conn = log_in_user(conn, user)

    {:ok, view, _html} = live(conn, "/calendar/#{mine.id}?view=month&date=2027-03-10")
    assert render(view) =~ "Mine"

    assert {:error, {:live_redirect, _}} =
             live(conn, "/calendar/#{theirs.id}?view=month&date=2027-03-10")
  end

  test "regular users can't use the staff filters", %{conn: conn, type: type} do
    confirmed(type, "Confirmed programme")
    conn = log_in_user(conn, user_fixture())

    {:ok, view, html} = calendar(conn, "status=pending&host=family")

    assert html =~ "Confirmed programme"
    refute has_element?(view, "#calendar-filter-dot")
    assert has_element?(view, "#calendar-filter-form input[value='mine']")
    refute has_element?(view, "#calendar-filter-form input[value='family']")
  end

  for role <- ~w(mod admin) do
    test "#{role}s can filter by status and host", %{conn: conn, type: type} do
      event(type, "Waiting on deposit",
        is_verified: true,
        is_deposit_paid: false,
        is_public: false,
        registrant_full_name: "Kaur family"
      )

      confirmed(type, "Morning Asa di Var")

      conn = log_in_user(conn, staff(unquote(role)))

      {:ok, _view, html} = calendar(conn, "status=awaiting")
      assert html =~ "Waiting on deposit"
      refute html =~ "Morning Asa di Var"

      {:ok, _view, html} = calendar(conn, "host=gurdwara")
      assert html =~ "Morning Asa di Var"
      refute html =~ "Waiting on deposit"

      {:ok, view, html} = calendar(conn, "host=mine")
      assert html =~ "Waiting on deposit"
      refute has_element?(view, "#calendar-filter-form input[value='mine']")
    end
  end

  test "changing a filter updates the URL and keeps it while navigating",
       %{conn: conn, type: type} do
    confirmed(type, "Morning path")

    {:ok, view, _html} = calendar(conn, "")

    view
    |> form("#calendar-filter-form", %{"filters" => %{"type" => [type.id]}})
    |> render_change()

    assert %{"date" => "2027-03-10", "type" => type_id} = patched_query(view)
    assert type_id == type.id

    view |> element("button[aria-label='Next month']") |> render_click()
    assert %{"date" => "2027-04-10", "type" => ^type_id} = patched_query(view)
  end

  defp patched_query(view) do
    view |> assert_patch() |> URI.parse() |> Map.fetch!(:query) |> URI.decode_query()
  end

  test "year view shows a dot on days with events and opens the day", %{conn: conn, type: type} do
    confirmed(type, "Morning path")

    {:ok, view, _html} = live(conn, "/calendar?view=year&date=2027-03-10")

    assert has_element?(view, "#year-view a[aria-label='March 10, 1 event']")
    view |> element("#year-view a[aria-label='March 10, 1 event']") |> render_click()
    assert %{"view" => "day", "date" => "2027-03-10"} = patched_query(view)
  end
end
