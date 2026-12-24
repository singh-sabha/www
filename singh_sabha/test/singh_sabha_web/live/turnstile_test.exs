defmodule SinghSabhaWeb.TurnstileTest do
  use SinghSabhaWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import SinghSabha.AccountsFixtures
  import SinghSabha.EventsFixtures

  alias SinghSabha.{Repo, Turnstile}
  alias SinghSabha.Accounts.User
  alias SinghSabha.Events.Event

  defp stub_siteverify(lv, success?) do
    test_pid = self()

    Req.Test.stub(Turnstile, fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      send(test_pid, {:siteverify, URI.decode_query(body)})
      Req.Test.json(conn, %{"success" => success?, "error-codes" => []})
    end)

    Req.Test.allow(Turnstile, self(), lv.pid)
  end

  defp booking_params(type) do
    %{
      "type" => type.id,
      "requested" => Date.to_iso8601(Date.add(Date.utc_today(), 30)),
      "occasion" => "Sehaj Path for Grandpa",
      "registrant_full_name" => "Test Guest",
      "registrant_email" => "guest@example.com",
      "registrant_phone_number" => "2505551234"
    }
  end

  describe "registration" do
    test "renders the widget", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/users/register")
      assert has_element?(lv, "#registration-turnstile[phx-hook=Turnstile]")
    end

    test "creates the account with a valid token", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/users/register")
      stub_siteverify(lv, true)
      email = unique_user_email()

      lv
      |> form("#registration_form", user: valid_user_attributes(email: email))
      |> render_submit(%{"cf-turnstile-response" => "good-token"})

      assert_received {:siteverify, %{"response" => "good-token", "secret" => _}}
      assert Repo.get_by(User, email: email)
    end

    test "refuses without a token", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/users/register")
      email = unique_user_email()

      html =
        lv
        |> form("#registration_form", user: valid_user_attributes(email: email))
        |> render_submit()

      assert html =~ "Please complete the verification"
      refute Repo.get_by(User, email: email)
    end

    test "refuses when Cloudflare rejects the token", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/users/register")
      stub_siteverify(lv, false)
      email = unique_user_email()

      lv
      |> form("#registration_form", user: valid_user_attributes(email: email))
      |> render_submit(%{"cf-turnstile-response" => "bad-token"})

      assert has_element?(lv, "#turnstile-error", "verification expired or failed")
      refute Repo.get_by(User, email: email)
    end
  end

  describe "booking an event" do
    setup do
      %{type: event_type_fixture(%{is_requestable: true})}
    end

    test "signed-out visitors must pass the check", %{conn: conn, type: type} do
      {:ok, lv, _html} = live(conn, ~p"/calendar/new")
      assert has_element?(lv, "#book-event-turnstile")

      lv
      |> form("form[phx-submit=book_event]", book_event: booking_params(type))
      |> render_submit()

      assert has_element?(lv, "#turnstile-error")
      refute Repo.get_by(Event, occasion: "Sehaj Path for Grandpa")

      stub_siteverify(lv, true)

      lv
      |> form("form[phx-submit=book_event]", book_event: booking_params(type))
      |> render_submit(%{"cf-turnstile-response" => "good-token"})

      assert_received {:siteverify, %{"response" => "good-token"}}
      assert Repo.get_by(Event, occasion: "Sehaj Path for Grandpa")
    end

    test "signed-in users skip it", %{conn: conn, type: type} do
      conn = log_in_user(conn, user_fixture())
      {:ok, lv, _html} = live(conn, ~p"/calendar/new")
      refute has_element?(lv, "#book-event-turnstile")
      stub_siteverify(lv, false)

      lv
      |> form("form[phx-submit=book_event]", book_event: booking_params(type))
      |> render_submit()

      refute_received {:siteverify, _}
      assert Repo.get_by(Event, occasion: "Sehaj Path for Grandpa")
    end

    test "a sent request opens its booking page", %{conn: conn, type: type} do
      conn = log_in_user(conn, user_fixture())
      {:ok, lv, _html} = live(conn, ~p"/calendar/new")

      {:error, {:live_redirect, %{to: to}}} =
        lv
        |> form("form[phx-submit=book_event]", book_event: booking_params(type))
        |> render_submit()

      event = Repo.get_by(Event, occasion: "Sehaj Path for Grandpa")
      assert to == "/bookings/#{event.status_token}"
    end

    test "picking Anand Karaj explains the steps", %{conn: conn, type: type} do
      ak = event_type_fixture(%{display_name: "Anand Karaj", is_requestable: true})
      {:ok, lv, _html} = live(log_in_user(conn, user_fixture()), ~p"/calendar/new")
      refute has_element?(lv, "#anand-karaj-guidance")

      lv |> form("form[phx-submit=book_event]", book_event: %{type: ak.id}) |> render_change()
      assert has_element?(lv, "#anand-karaj-guidance", "at least 4 weeks away")

      lv |> form("form[phx-submit=book_event]", book_event: %{type: type.id}) |> render_change()
      refute has_element?(lv, "#anand-karaj-guidance")
    end
  end
end
