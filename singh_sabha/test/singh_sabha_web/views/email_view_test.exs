defmodule SinghSabhaWeb.EmailViewTest do
  use SinghSabha.DataCase, async: true

  import Swoosh.TestAssertions
  import SinghSabha.AccountsFixtures

  alias SinghSabha.Events.{Event, EventNotifier, EventType}
  alias SinghSabha.Accounts.UserNotifier
  alias SinghSabhaWeb.EmailView
  alias SinghSabhaWeb.Helpers.Timezone

  @start ~U[2027-03-01 17:00:00Z]
  @finish ~U[2027-03-01 19:30:00Z]

  # Emails show local time. Derive the expectation from the tz database in use
  # rather than hard-coding an offset, which differs between tzdata releases.
  defp local_time(datetime) do
    datetime |> Timezone.utc_to_local() |> Calendar.strftime("%I:%M %p")
  end

  defp local_range, do: "#{local_time(@start)} - #{local_time(@finish)}"

  defp event(attrs \\ %{}) do
    struct!(
      %Event{
        id: "019fa02f-7e98-7940-8ec3-f02af5bde69a",
        occasion: "Anand Karaj",
        event_type: %EventType{
          id: "019fa02f-0000-7000-8000-000000000001",
          display_name: "Anand Karaj"
        },
        requested: ~D[2027-03-01],
        start: @start,
        end: @finish,
        is_public: true,
        note: "Langar for 120 guests",
        registrant_full_name: "Preet Kaur",
        registrant_email: "preet@example.com",
        registrant_phone_number: "2504752280"
      },
      attrs
    )
  end

  describe "event emails" do
    test "event_confirmation" do
      assert {:ok, _} = EventNotifier.event_confirmation(event())

      assert_email_sent(fn email ->
        assert email.html_body =~ "Event Booking Confirmation"
        assert email.html_body =~ "March 1, 2027"
        assert email.html_body =~ "Singh Sabha Logo"
      end)
    end

    test "event_denied" do
      assert {:ok, _} = EventNotifier.event_denied(event())
      assert_email_sent(fn email -> assert email.html_body =~ "Event Booking Update" end)
    end

    test "anand_karaj_approved shows local times" do
      assert {:ok, _} = EventNotifier.anand_karaj_approved(event(%{status_token: "tok123"}))

      assert_email_sent(fn email ->
        assert email.html_body =~ "Anand Karaj Date Approved"
        assert email.html_body =~ local_range()
        assert email.html_body =~ "Upload the Booking Form"
        assert email.html_body =~ "/bookings/tok123/anand-karaj"
      end)
    end

    test "event_approved renders the payment button" do
      html =
        Phoenix.View.render_to_string(EmailView, "event_approved.html",
          event: event(),
          payment_url: "https://example.com/pay"
        )

      assert html =~ "Event Booking Approved"
      assert html =~ ~s(href="https://example.com/pay")
      assert html =~ local_range()
    end

    test "all-day events say so instead of a time range" do
      html =
        Phoenix.View.render_to_string(EmailView, "event_approved.html",
          event: event(%{all_day: true}),
          payment_url: "https://example.com/pay"
        )

      assert html =~ "All day"
      refute html =~ local_time(@start)
    end

    test "admin_notification hides an empty note" do
      html = Phoenix.View.render_to_string(EmailView, "admin_notification.html", event: event())
      assert html =~ "Registrant Details"
      assert html =~ "Additional Notes"

      html =
        Phoenix.View.render_to_string(EmailView, "admin_notification.html",
          event: event(%{note: ""})
        )

      refute html =~ "Additional Notes"
    end

    test "staff emails link to what needs their attention" do
      id = "019fa02f-7e98-7940-8ec3-f02af5bde69a"

      assert Phoenix.View.render_to_string(EmailView, "admin_notification.html", event: event()) =~
               ~s|href="#{SinghSabhaWeb.Endpoint.url()}/users/notifications/#{id}"|

      assert Phoenix.View.render_to_string(EmailView, "anand_karaj_form_submitted.html",
               event: event()
             ) =~ ~s|href="#{SinghSabhaWeb.Endpoint.url()}/users/anand-karaj/#{id}"|

      assert Phoenix.View.render_to_string(EmailView, "admin_weekly_events.html",
               events_by_day: [{"Monday", [event()]}]
             ) =~ ~s|href="#{SinghSabhaWeb.Endpoint.url()}/calendar/#{id}"|
    end

    test "admin_upcoming_events lists events by day" do
      events_by_day = [
        {"Monday", [event()]},
        {"Tuesday", [event(%{all_day: true, occasion: "Akhand Path"})]}
      ]

      assert {:ok, _} = EventNotifier.admin_upcoming_events(events_by_day, ["admin@example.com"])

      assert_email_sent(fn email ->
        assert email.html_body =~ "Monday"
        assert email.html_body =~ local_time(@start)
        assert email.html_body =~ "All day"
      end)
    end
  end

  describe "account emails" do
    setup do
      %{user: unconfirmed_user_fixture()}
    end

    test "confirmation email greets by name and includes the link", %{user: user} do
      assert {:ok, _} = UserNotifier.deliver_login_instructions(user, "https://x.test/confirm")
      assert_email_sent(subject: "Confirmation Instructions")

      html =
        Phoenix.View.render_to_string(EmailView, "confirmation_instructions.html",
          user: user,
          url: "https://x.test/confirm"
        )

      assert html =~ "Hi Test User,"
      assert html =~ ~s(href="https://x.test/confirm")
    end

    test "magic link and update email templates render", %{user: user} do
      for template <- ["magic_link_instructions.html", "update_email_instructions.html"] do
        html =
          Phoenix.View.render_to_string(EmailView, template, user: user, url: "https://x.test/y")

        assert html =~ ~s(href="https://x.test/y")
      end
    end
  end
end
