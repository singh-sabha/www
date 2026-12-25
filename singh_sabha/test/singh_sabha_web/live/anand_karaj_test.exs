defmodule SinghSabhaWeb.AnandKarajTest do
  use SinghSabhaWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  import Swoosh.TestAssertions
  import SinghSabha.AccountsFixtures
  import SinghSabha.EventsFixtures

  alias SinghSabha.{AnandKaraj, Events, Repo, Storage}
  alias SinghSabha.Accounts.User
  alias SinghSabhaWeb.Helpers.BookingStatus

  @png Base.decode64!(
         "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=="
       )

  setup do
    type = event_type_fixture(%{display_name: "Anand Karaj", deposit: Decimal.new("500.00")})

    {:ok, booking} =
      Events.book_event(%{
        type: type.id,
        requested: Date.add(Date.utc_today(), 60),
        occasion: "Harpreet & Aman",
        registrant_full_name: "Test Family",
        registrant_email: "family@example.com",
        registrant_phone_number: "2505551234"
      })

    start = DateTime.new!(Date.add(Date.utc_today(), 60), ~T[17:00:00], "Etc/UTC")

    {:ok, approved} =
      Events.update_event(booking, %{
        start: start,
        end: DateTime.add(start, 2, :hour),
        is_verified: true
      })

    staff = user_fixture() |> User.role_changeset(%{role: "admin"}) |> Repo.update!()

    %{event: reload(approved), type: type, staff: staff}
  end

  defp reload(event), do: Events.get_event_by_status_token(event.status_token)

  defp upload(view, form_id, name) do
    file = "#{name}.png"

    view
    |> file_input(form_id, name, [%{name: file, content: @png, type: "image/png"}])
    |> render_upload(file)
  end

  defp upload_all(view, form_id) do
    upload(view, form_id, :signed_form)
    upload(view, form_id, :bride_id)
    upload(view, form_id, :groom_id)
  end

  test "Anand Karaj requests need four weeks' notice", %{type: type} do
    attrs = %{
      type: type.id,
      occasion: "Too soon",
      registrant_full_name: "Test Family",
      registrant_email: "family@example.com",
      registrant_phone_number: "2505551234"
    }

    assert {:error, changeset} =
             Events.book_event(Map.put(attrs, :requested, Date.add(Date.utc_today(), 14)))

    assert [{"Anand Karaj needs at least 4 weeks' notice" <> _, _}] =
             Keyword.get_values(changeset.errors, :requested)

    assert {:ok, _} =
             Events.book_event(Map.put(attrs, :requested, Date.add(Date.utc_today(), 30)))

    # Other event types aren't held to it.
    assert {:ok, _} =
             attrs
             |> Map.merge(%{
               type: event_type_fixture().id,
               requested: Date.add(Date.utc_today(), 3)
             })
             |> Events.book_event()
  end

  test "an approved booking asks for the form before the deposit", %{conn: conn, event: event} do
    assert AnandKaraj.stage(event) == :upload
    refute BookingStatus.awaiting_payment?(event)

    {:ok, view, _html} = live(conn, ~p"/bookings/#{event.status_token}")
    assert has_element?(view, "#complete-form")
    refute has_element?(view, "button", "Pay deposit")
  end

  test "sending without every file stores nothing", %{conn: conn, event: event} do
    {:ok, view, _html} = live(conn, ~p"/bookings/#{event.status_token}/anand-karaj")
    upload(view, "#anand-karaj-form", :bride_id)

    html = view |> form("#anand-karaj-form") |> render_submit()

    assert html =~ "Upload the booking form"
    assert html =~ "Upload a copy of the groom&#39;s ID"
    refute html =~ "Upload a copy of the bride&#39;s ID"
    assert AnandKaraj.stage(reload(event)) == :upload
  end

  test "family upload, staff check, then the deposit unlocks", ctx do
    %{conn: conn, event: event, staff: staff} = ctx

    {:ok, view, _html} = live(conn, ~p"/bookings/#{event.status_token}/anand-karaj")
    upload_all(view, "#anand-karaj-form")

    assert {:error, {:live_redirect, %{to: to}}} =
             view |> form("#anand-karaj-form") |> render_submit()

    assert to == ~p"/bookings/#{event.status_token}"
    assert_email_sent(subject: "Anand Karaj booking form received: Harpreet & Aman")

    uploaded = reload(event)
    form = AnandKaraj.form(uploaded)
    assert AnandKaraj.stage(uploaded) == :review
    assert BookingStatus.status(uploaded) |> elem(0) == "Form being checked"
    for key <- AnandKaraj.file_keys(form), do: assert({:ok, _, _} = Storage.get(key))

    # Nobody but staff can open the files.
    file = "/staff/files/" <> form.bride_id_key
    staff_conn = log_in_user(build_conn(), staff)
    assert get(staff_conn, file).status == 200
    assert get(log_in_user(build_conn(), user_fixture()), file).status == 404
    assert get(build_conn(), file).status == 302

    # Nor the staff page: a regular user is turned away, a visitor sent to log in.
    staff_page = ~p"/users/anand-karaj/#{event.id}"

    assert {:error, {:redirect, %{to: "/"}}} =
             live(log_in_user(build_conn(), user_fixture()), staff_page)

    assert {:error, {:redirect, %{to: "/users/log-in"}}} = live(build_conn(), staff_page)

    # Staff see it under Form due, ready to check, and mark it complete.
    {:ok, notifications, _} = live(staff_conn, ~p"/users/notifications?tab=form")
    assert has_element?(notifications, "#form-#{event.id}", "Ready to check")

    {:ok, staff_view, _} = live(staff_conn, ~p"/users/anand-karaj/#{event.id}")
    assert has_element?(staff_view, "#form-file-1")
    assert has_element?(staff_view, "#bride-id")
    staff_view |> element("#mark-complete") |> render_click()
    assert has_element?(staff_view, "#form-stage", "Form complete")
    assert_email_sent(subject: "Anand Karaj booking form accepted: Harpreet & Aman")

    completed = reload(event)
    assert AnandKaraj.stage(completed) == :complete
    assert BookingStatus.awaiting_payment?(completed)

    {:ok, status_view, _} = live(conn, ~p"/bookings/#{event.status_token}")
    assert has_element?(status_view, "button", "Pay deposit")

    # Deleting the booking removes the files too.
    {:ok, _} = Events.delete_event(completed)
    assert {:error, :not_found} = Storage.get(form.bride_id_key)
  end

  test "staff can ask for a new copy", %{conn: conn, event: event, staff: staff} do
    {:ok, view, _} = live(conn, ~p"/bookings/#{event.status_token}/anand-karaj")
    upload_all(view, "#anand-karaj-form")
    view |> form("#anand-karaj-form") |> render_submit()
    assert_email_sent(subject: "Anand Karaj booking form received: Harpreet & Aman")
    old_keys = event |> reload() |> AnandKaraj.form() |> AnandKaraj.file_keys()

    {:ok, staff_view, _} =
      live(log_in_user(build_conn(), staff), ~p"/users/anand-karaj/#{event.id}")

    staff_view |> element("#ask-new-copy") |> render_click()

    assert staff_view |> form("#return-form", return: %{changes_note: ""}) |> render_submit() =~
             "Tell the family what needs fixing"

    staff_view
    |> form("#return-form", return: %{changes_note: "The groom's ID is blurry."})
    |> render_submit()

    assert_email_sent(subject: "Please send a new copy of your Anand Karaj form: Harpreet & Aman")
    assert AnandKaraj.stage(reload(event)) == :upload
    for key <- old_keys, do: assert({:error, :not_found} = Storage.get(key))

    # The family sees why, and can upload again.
    {:ok, family_view, _} = live(conn, ~p"/bookings/#{event.status_token}/anand-karaj")
    assert has_element?(family_view, "#changes-note", "The groom's ID is blurry.")
  end

  test "the staff page keeps a history of uploads and decisions", ctx do
    %{conn: conn, event: event, staff: staff} = ctx
    staff = staff |> Ecto.Changeset.change(full_name: "Simran Kaur") |> Repo.update!()

    family_upload = fn ->
      {:ok, view, _} = live(conn, ~p"/bookings/#{event.status_token}/anand-karaj")
      upload_all(view, "#anand-karaj-form")
      view |> form("#anand-karaj-form") |> render_submit()
    end

    family_upload.()
    {:ok, view, _} = live(log_in_user(build_conn(), staff), ~p"/users/anand-karaj/#{event.id}")
    view |> element("#ask-new-copy") |> render_click()
    view |> form("#return-form", return: %{changes_note: "Blurry ID."}) |> render_submit()

    family_upload.()
    {:ok, view, _} = live(log_in_user(build_conn(), staff), ~p"/users/anand-karaj/#{event.id}")
    view |> element("#mark-complete") |> render_click()

    entries = view |> element("#form-history") |> render()
    assert entries =~ "Family uploaded the form (1 page, both IDs)"
    assert entries =~ "Simran Kaur (admin) asked for a new copy"
    assert entries =~ "Blurry ID."
    assert entries =~ "Simran Kaur (admin) marked it complete"

    assert ~w(uploaded returned uploaded completed) ==
             event |> AnandKaraj.history() |> Enum.map(& &1.action)
  end

  test "open pages update live as the form moves along", %{conn: conn, event: event, staff: staff} do
    {:ok, staff_view, _} =
      live(log_in_user(build_conn(), staff), ~p"/users/anand-karaj/#{event.id}")

    assert has_element?(staff_view, "#form-stage", "Waiting on the family")

    {:ok, family_view, _} = live(conn, ~p"/bookings/#{event.status_token}/anand-karaj")
    upload_all(family_view, "#anand-karaj-form")
    family_view |> form("#anand-karaj-form") |> render_submit()

    assert render(staff_view) =~ "Ready to check"
    assert has_element?(staff_view, "#form-history", "Family uploaded the form")

    # A family still on the upload page leaves it once staff attach paper copies.
    staff_view |> element("#ask-new-copy") |> render_click()

    staff_view
    |> form("#return-form", return: %{changes_note: "Re-scan please."})
    |> render_submit()

    {:ok, family_view, _} = live(conn, ~p"/bookings/#{event.status_token}/anand-karaj")

    upload_all(staff_view, "#paper-form")
    staff_view |> form("#paper-form") |> render_submit()

    assert_redirect(family_view, ~p"/bookings/#{event.status_token}")
  end

  test "staff can attach paper copies, which completes the form", ctx do
    {:ok, view, _} =
      live(log_in_user(ctx.conn, ctx.staff), ~p"/users/anand-karaj/#{ctx.event.id}")

    upload_all(view, "#paper-form")
    view |> form("#paper-form") |> render_submit()

    assert has_element?(view, "#form-stage", "Form complete")
    assert AnandKaraj.stage(reload(ctx.event)) == :complete
  end

  test "the upload page closes once a form is in", %{conn: conn, event: event} do
    {:ok, view, _} = live(conn, ~p"/bookings/#{event.status_token}/anand-karaj")
    upload_all(view, "#anand-karaj-form")
    view |> form("#anand-karaj-form") |> render_submit()

    assert {:error, {:live_redirect, _}} =
             live(conn, ~p"/bookings/#{event.status_token}/anand-karaj")
  end

  test "only staff open the staff form page", %{conn: conn, event: event} do
    assert {:error, {:redirect, _}} =
             live(log_in_user(conn, user_fixture()), ~p"/users/anand-karaj/#{event.id}")
  end

  test "other bookings don't get the form", %{conn: conn} do
    {:ok, other} =
      Events.book_event(%{
        type: event_type_fixture().id,
        requested: Date.add(Date.utc_today(), 30),
        occasion: "Sehaj Path",
        registrant_full_name: "Test",
        registrant_email: "t@example.com",
        registrant_phone_number: "2505551234"
      })

    assert {:error, {:live_redirect, _}} =
             live(conn, ~p"/bookings/#{other.status_token}/anand-karaj")
  end

  describe "form reminders" do
    setup %{event: event} do
      approved_at = DateTime.add(DateTime.utc_now(:second), -8, :day)
      {:ok, event} = Events.update_event(event, %{approved_at: approved_at})
      %{event: reload(event), approved_at: approved_at}
    end

    test "remind the family after a week, and tell staff a week later", %{event: event} do
      now = DateTime.utc_now(:second)

      assert %{reminded: 1, overdue: 0} = AnandKaraj.send_form_reminders(now)

      assert_email_sent(
        subject: "Reminder: upload your Anand Karaj booking form: Harpreet & Aman"
      )

      assert %{reminded: 0, overdue: 0} = AnandKaraj.send_form_reminders(now)

      later = DateTime.add(now, 7, :day)
      assert %{reminded: 0, overdue: 1} = AnandKaraj.send_form_reminders(later)
      assert_email_sent(subject: "Anand Karaj booking form overdue: Harpreet & Aman")
      assert reload(event).form_overdue_at
    end

    test "stop once the form is uploaded", %{event: event, staff: staff} do
      AnandKaraj.upload(
        event,
        %{
          form: [{@png, "image/png", "png"}],
          bride: {@png, "image/png", "png"},
          groom: {@png, "image/png", "png"}
        },
        staff
      )

      assert %{reminded: 0, overdue: 0} = AnandKaraj.send_form_reminders()
    end

    test "staff see an overdue form in Notifications", %{conn: conn, event: event, staff: staff} do
      AnandKaraj.send_form_reminders()
      AnandKaraj.send_form_reminders(DateTime.add(DateTime.utc_now(:second), 7, :day))
      assert reload(event).form_overdue_at

      {:ok, _view, html} = conn |> log_in_user(staff) |> live(~p"/users/notifications?tab=form")
      assert html =~ "Waiting on the form · Overdue"
    end
  end

  test "staff can't take the deposit while the form is due", %{event: event, staff: staff} do
    {:ok, view, _html} = live(log_in_user(build_conn(), staff), ~p"/calendar/#{event.id}")

    refute has_element?(view, "button[phx-click=mark_deposit_paid]")
    refute has_element?(view, "button[phx-click=resend_payment_link]")

    render_click(view, "mark_deposit_paid", %{"event-id" => event.id})
    refute reload(event).is_deposit_paid
  end

  test "a booking paid before the online form doesn't ask for one", %{event: event} do
    {:ok, paid} = Events.update_event(event, %{is_deposit_paid: true})
    assert SinghSabha.AnandKaraj.stage(reload(paid)) == nil
  end
end
