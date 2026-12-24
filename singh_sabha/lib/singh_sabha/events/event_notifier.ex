defmodule SinghSabha.Events.EventNotifier do
  use Phoenix.Swoosh,
    view: SinghSabhaWeb.EmailView,
    layout: {SinghSabhaWeb.LayoutView, :email}

  alias SinghSabha.{Accounts, MailingLists, Mailer, Payments}

  require Logger

  @from {"Gurdwara Singh Sabha of Victoria", "no-reply@singhsabha.net"}

  def event_confirmation(event) do
    new()
    |> to(event.registrant_email)
    |> from(@from)
    |> subject("Event booking request received: #{event.occasion}")
    |> render_body("event_confirmation.html", %{event: event})
    |> Mailer.deliver()
  end

  def event_approved(event) do
    cond do
      SinghSabha.AnandKaraj.applies?(event) -> anand_karaj_approved(event)
      Payments.deposit_required?(event) -> approved_with_payment(event)
      true -> approved_free(event)
    end
  end

  defp approved_free(event) do
    new()
    |> to(event.registrant_email)
    |> from(@from)
    |> subject("Event confirmed: #{event.occasion}")
    |> render_body("event_approved.html", %{event: event, payment_url: nil})
    |> Mailer.deliver()
  end

  defp approved_with_payment(event) do
    with {:ok, session} <- Payments.create_checkout_session(event) do
      new()
      |> to(event.registrant_email)
      |> from(@from)
      |> subject("Event approved: #{event.occasion}")
      |> render_body("event_approved.html", %{event: event, payment_url: session.url})
      |> Mailer.deliver()
    else
      {:error, reason} ->
        Logger.error(
          "Failed to create checkout session for event #{event.id}: #{inspect(reason)}"
        )

        {:error, :checkout_session_failed}
    end
  end

  def anand_karaj_approved(event) do
    new()
    |> to(event.registrant_email)
    |> from(@from)
    |> subject("Anand Karaj date approved: #{event.occasion}")
    |> render_body("anand_karaj_approved.html", %{event: event})
    |> Mailer.deliver()
  end

  def event_denied(event) do
    new()
    |> to(event.registrant_email)
    |> from(@from)
    |> subject("Event request update: #{event.occasion}")
    |> render_body("event_denied.html", %{event: event})
    |> Mailer.deliver()
  end

  # Every confirmed admin and mod gets new booking requests, plus anyone on the
  # mailing list. In dev the Local adapter keeps these in /dev/mailbox.
  def admin_notification(event) do
    admin_emails =
      (Accounts.list_staff_emails() ++ Enum.map(MailingLists.list_subscribers(), & &1.email))
      |> Enum.uniq()

    case admin_emails do
      [] ->
        {:ok, :no_subscribers}

      emails ->
        new()
        |> to(emails)
        |> from(@from)
        |> subject("New event booking: #{event.occasion}")
        |> render_body("admin_notification.html", %{event: event})
        |> Mailer.deliver()
    end
  end

  def anand_karaj_form_submitted(event) do
    case Accounts.list_staff_emails() do
      [] ->
        {:ok, :no_staff}

      emails ->
        new()
        |> to(emails)
        |> from(@from)
        |> subject("Anand Karaj booking form received: #{event.occasion}")
        |> render_body("anand_karaj_form_submitted.html", %{event: event})
        |> Mailer.deliver()
    end
  end

  def anand_karaj_form_accepted(event) do
    new()
    |> to(event.registrant_email)
    |> from(@from)
    |> subject("Anand Karaj booking form accepted: #{event.occasion}")
    |> render_body("anand_karaj_form_accepted.html", %{event: event})
    |> Mailer.deliver()
  end

  def anand_karaj_form_returned(event) do
    new()
    |> to(event.registrant_email)
    |> from(@from)
    |> subject("Please send a new copy of your Anand Karaj form: #{event.occasion}")
    |> render_body("anand_karaj_form_returned.html", %{event: event})
    |> Mailer.deliver()
  end

  def anand_karaj_form_reminder(event) do
    new()
    |> to(event.registrant_email)
    |> from(@from)
    |> subject("Reminder: upload your Anand Karaj booking form: #{event.occasion}")
    |> render_body("anand_karaj_form_reminder.html", %{event: event})
    |> Mailer.deliver()
  end

  def anand_karaj_form_overdue(event, days) do
    case Accounts.list_staff_emails() do
      [] ->
        {:ok, :no_staff}

      emails ->
        new()
        |> to(emails)
        |> from(@from)
        |> subject("Anand Karaj booking form overdue: #{event.occasion}")
        |> render_body("anand_karaj_form_overdue.html", %{event: event, days: days})
        |> Mailer.deliver()
    end
  end

  def deposit_paid(event) do
    new()
    |> to(event.registrant_email)
    |> from(@from)
    |> subject("Booking confirmed: #{event.occasion}")
    |> render_body("deposit_paid.html", %{event: event})
    |> Mailer.deliver()
  end

  def deposit_received(event) do
    case Accounts.list_staff_emails() do
      [] ->
        {:ok, :no_staff}

      emails ->
        new()
        |> to(emails)
        |> from(@from)
        |> subject("Deposit received: #{event.occasion}")
        |> render_body("deposit_received.html", %{event: event})
        |> Mailer.deliver()
    end
  end

  def admin_upcoming_events(events_by_day, admin_emails) do
    new()
    |> to(admin_emails)
    |> from(@from)
    |> subject("Weekly events schedule")
    |> render_body("admin_weekly_events.html", %{events_by_day: events_by_day})
    |> Mailer.deliver()
  end
end
