defmodule SinghSabhaWeb.PaymentControllerTest do
  use SinghSabhaWeb.ConnCase, async: false

  import Swoosh.TestAssertions
  import SinghSabha.AccountsFixtures
  import SinghSabha.EventsFixtures

  alias SinghSabha.{CheckoutSessionStub, Events, Repo}
  alias SinghSabha.Accounts.User

  setup do
    type = event_type_fixture(%{deposit: Decimal.new("100.00")})

    {:ok, booking} =
      Events.book_event(%{
        type: type.id,
        requested: Date.add(Date.utc_today(), 30),
        occasion: "Sukhmani Sahib for Nani Ji",
        registrant_full_name: "Test Family",
        registrant_email: "family@example.com",
        registrant_phone_number: "2505551234"
      })

    start = DateTime.new!(Date.add(Date.utc_today(), 30), ~T[17:00:00], "Etc/UTC")

    {:ok, event} =
      Events.update_event(booking, %{
        start: start,
        end: DateTime.add(start, 2, :hour),
        is_verified: true
      })

    user_fixture() |> User.role_changeset(%{role: "admin"}) |> Repo.update!()
    %{event: Events.get_event(event.id)}
  end

  defp paid_session(event, id \\ "cs_paid") do
    CheckoutSessionStub.put(id, %{
      id: id,
      payment_status: "paid",
      metadata: %{"event_id" => event.id}
    })

    id
  end

  test "a paid checkout confirms the booking once and lands on its page", %{
    conn: conn,
    event: event
  } do
    sid = paid_session(event)

    conn = get(conn, ~p"/payment/success?#{[session_id: sid, event_id: event.id]}")
    assert redirected_to(conn) == ~p"/bookings/#{event.status_token}"
    assert Phoenix.Flash.get(conn.assigns.flash, :success) =~ "Your booking is confirmed"
    assert Events.get_event(event.id).is_deposit_paid

    assert_email_sent(subject: "Booking confirmed: Sukhmani Sahib for Nani Ji")
    assert_email_sent(subject: "Deposit received: Sukhmani Sahib for Nani Ji")

    # Coming back again (or the webhook arriving too) doesn't email twice.
    get(build_conn(), ~p"/payment/success?#{[session_id: sid, event_id: event.id]}")
    refute_email_sent()
  end

  test "a session for another booking or an unpaid one changes nothing", %{
    conn: conn,
    event: event
  } do
    CheckoutSessionStub.put("cs_other", %{
      id: "cs_other",
      payment_status: "paid",
      metadata: %{"event_id" => Ecto.UUID.generate()}
    })

    CheckoutSessionStub.put("cs_unpaid", %{
      id: "cs_unpaid",
      payment_status: "unpaid",
      metadata: %{"event_id" => event.id}
    })

    for sid <- ["cs_other", "cs_unpaid", "cs_missing"] do
      conn = get(conn, ~p"/payment/success?#{[session_id: sid, event_id: event.id]}")
      assert redirected_to(conn) == ~p"/bookings/#{event.status_token}"
      assert Phoenix.Flash.get(conn.assigns.flash, :error) =~ "couldn't confirm your payment"
    end

    refute Events.get_event(event.id).is_deposit_paid
    refute_email_sent()
  end

  test "backing out of checkout keeps the booking", %{conn: conn, event: event} do
    conn = get(conn, ~p"/payment/cancel?#{[session_id: "cs_x", event_id: event.id]}")

    assert redirected_to(conn) == ~p"/bookings/#{event.status_token}"
    assert Phoenix.Flash.get(conn.assigns.flash, :info) =~ "Your date is still held"
    assert %{is_deposit_paid: false} = Events.get_event(event.id)
  end

  test "an unknown booking goes home", %{conn: conn} do
    for path <- [
          ~p"/payment/success?event_id=nope",
          ~p"/payment/cancel?event_id=nope",
          ~p"/payment/cancel"
        ] do
      assert redirected_to(get(conn, path)) == ~p"/"
    end
  end

  describe "Stripe webhook" do
    @secret "whsec_test_secret"

    setup do
      Application.put_env(:singh_sabha, :stripe_webhook_secret, @secret)
      on_exit(fn -> Application.delete_env(:singh_sabha, :stripe_webhook_secret) end)
    end

    defp signed_post(conn, payload, secret \\ @secret) do
      t = System.system_time(:second)
      sig = :crypto.mac(:hmac, :sha256, secret, "#{t}.#{payload}") |> Base.encode16(case: :lower)

      conn
      |> put_req_header("stripe-signature", "t=#{t},v1=#{sig}")
      |> put_req_header("content-type", "application/json")
      |> post("/stripe/webhook", payload)
    end

    defp completed(event) do
      Jason.encode!(%{
        id: "evt_1",
        object: "event",
        type: "checkout.session.completed",
        data: %{
          object: %{
            id: "cs_hook",
            object: "checkout.session",
            payment_status: "paid",
            metadata: %{event_id: event.id}
          }
        }
      })
    end

    test "records the deposit when Stripe confirms the payment", %{conn: conn, event: event} do
      assert signed_post(conn, completed(event)).status == 200
      assert Events.get_event(event.id).is_deposit_paid
      assert_email_sent(subject: "Booking confirmed: Sukhmani Sahib for Nani Ji")
    end

    test "rejects a bad signature", %{conn: conn, event: event} do
      assert signed_post(conn, completed(event), "whsec_wrong").status == 400
      refute Events.get_event(event.id).is_deposit_paid
    end

    test "answers 503 until a secret is configured", %{conn: conn, event: event} do
      Application.delete_env(:singh_sabha, :stripe_webhook_secret)
      assert signed_post(conn, completed(event)).status == 503
    end
  end
end
