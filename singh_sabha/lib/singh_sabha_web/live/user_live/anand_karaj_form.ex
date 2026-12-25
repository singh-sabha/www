defmodule SinghSabhaWeb.UserLive.AnandKarajForm do
  @moduledoc """
  Staff page for an Anand Karaj booking's form: check what the family
  uploaded and mark it complete or ask for a new copy, or attach paper copies.
  """
  use SinghSabhaWeb, :live_view

  alias SinghSabha.{AnandKaraj, Events, Repo}
  alias SinghSabha.AnandKaraj.Form
  alias SinghSabha.Events.EventNotifier
  alias SinghSabhaWeb.AnandKarajUploads
  alias SinghSabhaWeb.Helpers.{Timezone, User}

  @impl true
  def render(assigns) do
    ~H"""
    <div class="mx-auto max-w-5xl space-y-6">
      <div class="space-y-1">
        <.link
          navigate={~p"/users/notifications?#{[tab: back_tab(@stage)]}"}
          class="inline-flex items-center gap-1 text-sm text-base-content/60 hover:text-base-content"
        >
          <.icon name="hero-arrow-left" class="size-4" /> Notifications
        </.link>
        <div class="flex flex-wrap items-center gap-3">
          <h1 class="text-3xl font-semibold tracking-tight">{@event.occasion}</h1>
          <span id="form-stage" class="badge badge-sm gap-1.5 border-base-300 bg-base-100">
            <span class={["size-1.5 rounded-full", stage_dot(@stage)]}></span>
            {stage_label(@stage)}
          </span>
        </div>
        <p class="text-sm text-base-content/60">
          Anand Karaj · {Timezone.datetime_range(@event)}
        </p>
      </div>

      <div class="grid gap-8 lg:grid-cols-[minmax(0,1fr)_18rem]">
        <div class="min-w-0 space-y-6">
          <.detail_list>
            <.detail_item icon="hero-user" label="Contact">
              {@event.registrant_full_name}
            </.detail_item>
            <.detail_item :if={@event.registrant_phone_number} icon="hero-phone" label="Phone">
              <a href={"tel:#{@event.registrant_phone_number}"} class="link">
                {@event.registrant_phone_number}
              </a>
            </.detail_item>
            <.detail_item :if={@event.registrant_email} icon="hero-envelope" label="Email">
              <a href={"mailto:#{@event.registrant_email}"} class="link">{@event.registrant_email}</a>
            </.detail_item>
            <.detail_item :if={@form && @form.uploaded_at} icon="hero-arrow-up-tray" label="Uploaded">
              {format_time(@form.uploaded_at)}{if @form.uploaded_by,
                do: " by #{staff_name(@form.uploaded_by)} (paper copy)"}
            </.detail_item>
            <.detail_item :if={@stage == :complete} icon="hero-check-badge" label="Completed">
              {format_time(@form.completed_at)}{if @form.completed_by,
                do: " by #{staff_name(@form.completed_by)}"}
            </.detail_item>
          </.detail_list>

          <section :if={@stage in [:review, :complete]} class="space-y-3">
            <h2 class="text-sm font-semibold">Files</h2>
            <ul id="form-files" class="rounded-lg border border-base-300">
              <.file_row
                :for={{key, i} <- Enum.with_index(@form.form_keys, 1)}
                id={"form-file-#{i}"}
                key={key}
                label={
                  if length(@form.form_keys) > 1,
                    do: "Form, page #{i}",
                    else: "Booking form"
                }
              />
              <.file_row id="bride-id" key={@form.bride_id_key} label="Bride's ID" />
              <.file_row id="groom-id" key={@form.groom_id_key} label="Groom's ID" />
            </ul>
          </section>

          <div
            :if={@stage == :review}
            class="space-y-4 rounded-lg border border-base-300 p-4 sm:p-6"
          >
            <div class="space-y-1">
              <h2 class="font-semibold">Is everything in order?</h2>
              <p class="text-sm text-base-content/70">
                Check the form is filled in, with names and phone numbers for both families, and both IDs are readable. Marking it complete
                lets the family pay the deposit.
              </p>
            </div>
            <div :if={!@returning} class="flex flex-wrap justify-end gap-2">
              <.button id="ask-new-copy" phx-click="start_return" class="btn border-base-300">
                Ask for a new copy
              </.button>
              <.button id="mark-complete" phx-click="complete" class="btn btn-primary">
                <.icon name="hero-check" class="size-4" /> Mark complete
              </.button>
            </div>
            <.form
              :if={@returning}
              for={@return_form}
              id="return-form"
              phx-change="validate_return"
              phx-submit="return"
            >
              <.input
                field={@return_form[:changes_note]}
                type="textarea"
                rows="3"
                label="What needs fixing?"
                placeholder="e.g. The groom's ID photo is blurry, please upload a clearer one."
              />
              <p class="mb-3 text-xs text-base-content/60">
                The family gets an email with this message. Their uploaded files are deleted.
              </p>
              <div class="flex justify-end gap-2">
                <.button type="button" phx-click="cancel_return" class="btn btn-ghost">
                  Cancel
                </.button>
                <.button class="btn btn-primary" phx-disable-with="Sending...">Send back</.button>
              </div>
            </.form>
          </div>

          <%= if @stage == :upload do %>
            <div class="space-y-1 rounded-lg border border-base-300 p-4 text-sm sm:p-6">
              <p class="font-medium">Waiting on the family</p>
              <p :if={@form && @form.changes_note} class="text-base-content/70">
                You asked for a new copy. They haven't uploaded it yet. Your note is in the history.
              </p>
              <p :if={!(@form && @form.changes_note)} class="text-base-content/70">
                They haven't uploaded the form yet.
              </p>
            </div>

            <details
              id="paper-copies"
              phx-mounted={JS.ignore_attributes(["open"])}
              class="group rounded-lg border border-base-300"
            >
              <summary class="flex cursor-pointer list-none items-center justify-between p-4 font-medium sm:px-6">
                Attach paper copies instead
                <.icon
                  name="hero-chevron-down"
                  class="size-4 transition-transform group-open:rotate-180"
                />
              </summary>
              <.form
                for={to_form(%{}, as: :paper)}
                id="paper-form"
                phx-change="validate_paper"
                phx-submit="attach_paper"
                class="space-y-4 border-t border-base-300 p-4 sm:p-6"
              >
                <p class="text-sm text-base-content/70">
                  If the family brought a paper form in, scan or photograph it with their IDs. It's
                  marked complete straight away.
                </p>
                <AnandKarajUploads.fields uploads={@uploads} errors={@errors} />
                <div class="flex justify-end">
                  <.button id="attach-paper" class="btn btn-primary" phx-disable-with="Attaching...">
                    Attach and mark complete
                  </.button>
                </div>
              </.form>
            </details>
          <% end %>
        </div>

        <aside class="lg:sticky lg:top-6 lg:self-start">
          <h2 class="mb-4 text-sm font-semibold">History</h2>
          <ol id="form-history" class="relative ml-3 border-l border-base-300">
            <li :if={@event.approved_at} id="history-approved" class="relative pb-6 pl-6">
              <span class="absolute -left-3 top-0 flex size-6 items-center justify-center rounded-full border border-base-300 bg-base-100 text-base-content/70">
                <.icon name="hero-calendar-days" class="size-3.5" />
              </span>
              <p class="text-sm leading-6">Date approved and booking form requested</p>
              <time class="mt-0.5 block text-xs text-base-content/60">
                {Timezone.format(@event.approved_at, "%b %-d, %Y · %-I:%M %p")}
              </time>
            </li>
            <li
              :for={entry <- @history}
              id={"history-#{entry.id}"}
              class="relative pb-6 pl-6 last:pb-0"
            >
              <span class={[
                "absolute -left-3 top-0 flex size-6 items-center justify-center rounded-full border bg-base-100",
                history_ring(entry.action)
              ]}>
                <.icon name={history_icon(entry.action)} class="size-3.5" />
              </span>
              <p class="text-sm leading-6">{history_text(entry)}</p>
              <p
                :if={entry.note}
                class="mt-1 rounded-md bg-base-200 px-2.5 py-1.5 text-sm text-base-content/80"
              >
                {entry.note}
              </p>
              <time class="mt-0.5 block text-xs text-base-content/60">
                {Timezone.format(entry.inserted_at, "%b %-d, %Y · %-I:%M %p")}
              </time>
            </li>
            <li :if={next = next_step(@stage)} id="history-next" class="relative pl-6">
              <span class="absolute -left-3 top-0 flex size-6 items-center justify-center rounded-full border border-dashed border-base-content/30 bg-base-100">
                <span class="size-1.5 animate-pulse rounded-full bg-base-content/40"></span>
              </span>
              <p class="text-sm leading-6 text-base-content/60">{next}</p>
            </li>
          </ol>
        </aside>
      </div>
    </div>
    """
  end

  attr :id, :string, required: true
  attr :key, :string, required: true
  attr :label, :string, required: true

  defp file_row(assigns) do
    assigns = assign(assigns, :pdf?, String.ends_with?(assigns.key, ".pdf"))

    ~H"""
    <li class="border-b border-base-300 last:border-b-0">
      <a
        id={@id}
        href={"/staff/files/" <> @key}
        target="_blank"
        rel="noopener"
        class="flex items-center gap-3 px-4 py-3 text-sm transition-colors hover:bg-base-200 sm:px-6"
      >
        <.icon
          name={if @pdf?, do: "hero-document-text", else: "hero-photo"}
          class="size-5 shrink-0 text-base-content/60"
        />
        <span class="flex-1 font-medium">{@label}</span>
        <span class="text-xs text-base-content/60">{if @pdf?, do: "PDF", else: "Image"}</span>
        <.icon name="hero-arrow-top-right-on-square" class="size-4 text-base-content/50" />
      </a>
    </li>
    """
  end

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    event = User.privileged?(socket.assigns.current_scope) && Events.get_event(id)

    if event && AnandKaraj.applies?(event) do
      if connected?(socket), do: Phoenix.PubSub.subscribe(SinghSabha.PubSub, "events")

      {:ok,
       socket
       |> assign(page_title: "Anand Karaj booking form", returning: false, errors: %{})
       |> load(event)
       |> AnandKarajUploads.allow()}
    else
      {:ok, socket |> put_flash(:error, "Booking form not found.") |> redirect(to: ~p"/")}
    end
  end

  defp load(socket, event) do
    form =
      event |> AnandKaraj.form() |> then(&(&1 && Repo.preload(&1, [:uploaded_by, :completed_by])))

    assign(socket,
      event: event,
      form: form,
      history: AnandKaraj.history(event),
      stage: AnandKaraj.stage(event),
      return_form: to_form(Form.return_changeset(form || %Form{}, %{}), as: :return)
    )
  end

  defp reload(socket), do: load(socket, Events.get_event(socket.assigns.event.id))

  # Stay in step with the family and other staff: uploads, decisions, deletion.
  @impl true
  def handle_info({msg, %{id: id}}, %{assigns: %{event: %{id: id}}} = socket)
      when msg in [:event_updated, :event_deleted] do
    case Events.get_event(id) do
      nil ->
        {:noreply,
         socket
         |> put_flash(:info, "This booking was deleted.")
         |> push_navigate(to: ~p"/users/notifications")}

      event ->
        stage = socket.assigns.stage
        socket = load(socket, event)
        # A half-written "Send back" note only makes sense while the form is still in review.
        {:noreply,
         if(socket.assigns.stage == stage, do: socket, else: assign(socket, :returning, false))}
    end
  end

  def handle_info(_message, socket), do: {:noreply, socket}

  defp broadcast(socket) do
    Phoenix.PubSub.broadcast(
      SinghSabha.PubSub,
      "events",
      {:event_updated, socket.assigns.event}
    )

    socket
  end

  @impl true
  def handle_event("complete", _params, %{assigns: %{stage: :review}} = socket) do
    {:ok, _} = AnandKaraj.complete(socket.assigns.form, socket.assigns.current_scope.user)
    socket = reload(socket) |> broadcast()
    EventNotifier.anand_karaj_form_accepted(socket.assigns.event)

    {:noreply,
     put_flash(socket, :success, "Marked complete. The family can now pay the deposit.")}
  end

  def handle_event("start_return", _params, socket),
    do: {:noreply, assign(socket, :returning, true)}

  def handle_event("cancel_return", _params, socket),
    do: {:noreply, assign(socket, :returning, false)}

  def handle_event("validate_return", %{"return" => params}, socket) do
    changeset =
      socket.assigns.form |> Form.return_changeset(params) |> Map.put(:action, :validate)

    {:noreply, assign(socket, :return_form, to_form(changeset, as: :return))}
  end

  def handle_event("return", %{"return" => params}, %{assigns: %{stage: :review}} = socket) do
    case AnandKaraj.request_new_copy(
           socket.assigns.form,
           params,
           socket.assigns.current_scope.user
         ) do
      {:ok, _} ->
        socket = socket |> assign(:returning, false) |> reload() |> broadcast()
        EventNotifier.anand_karaj_form_returned(socket.assigns.event)
        {:noreply, put_flash(socket, :success, "We've asked the family for a new copy.")}

      {:error, changeset} ->
        {:noreply, assign(socket, :return_form, to_form(changeset, as: :return))}
    end
  end

  def handle_event("validate_paper", _params, socket) do
    errors = Map.take(socket.assigns.errors, Map.keys(AnandKarajUploads.missing(socket)))
    {:noreply, assign(socket, :errors, errors)}
  end

  def handle_event("cancel_upload", %{"name" => name, "ref" => ref}, socket)
      when name in ~w(signed_form bride_id groom_id) do
    {:noreply, cancel_upload(socket, String.to_existing_atom(name), ref)}
  end

  def handle_event("attach_paper", _params, %{assigns: %{stage: :upload}} = socket) do
    case AnandKarajUploads.missing(socket) do
      missing when missing != %{} ->
        {:noreply, assign(socket, :errors, missing)}

      _ ->
        files = AnandKarajUploads.consume(socket)

        case AnandKaraj.upload(socket.assigns.event, files, socket.assigns.current_scope.user) do
          {:ok, _} ->
            socket = reload(socket) |> broadcast()
            EventNotifier.anand_karaj_form_accepted(socket.assigns.event)
            {:noreply, put_flash(socket, :success, "Attached and marked complete.")}

          {:error, _} ->
            {:noreply, put_flash(socket, :error, "We couldn't save the files. Please try again.")}
        end
    end
  end

  # A stale button (someone else already acted): just show the current state.
  def handle_event(_event, _params, socket), do: {:noreply, reload(socket)}

  defp format_time(datetime),
    do: datetime |> Timezone.utc_to_local() |> Calendar.strftime("%B %-d, %Y at %-I:%M %p")

  defp stage_label(:upload), do: "Waiting on the family"
  defp stage_label(:review), do: "Ready to check"
  defp stage_label(:complete), do: "Form complete"
  defp stage_label(nil), do: "Not approved yet"

  defp stage_dot(:complete), do: "bg-green-600 dark:bg-green-500"
  defp stage_dot(nil), do: "bg-neutral-400"
  defp stage_dot(_), do: "bg-yellow-600 dark:bg-yellow-500"

  defp back_tab(:complete), do: "awaiting"
  defp back_tab(_), do: "form"

  # The step still to come, shown at the end of the timeline.
  defp next_step(:upload), do: "Waiting for the family to upload the form"
  defp next_step(:review), do: "Ready for you to check"
  defp next_step(_stage), do: nil

  defp history_ring("completed"), do: "border-success/50 text-success"
  defp history_ring("attached"), do: "border-success/50 text-success"
  defp history_ring("returned"), do: "border-warning/60 text-warning"
  defp history_ring("overdue"), do: "border-error/50 text-error"
  defp history_ring(_action), do: "border-base-300 text-base-content/70"

  defp history_icon("uploaded"), do: "hero-arrow-up-tray"
  defp history_icon("attached"), do: "hero-paper-clip"
  defp history_icon("returned"), do: "hero-arrow-uturn-left"
  defp history_icon("completed"), do: "hero-check-circle"
  defp history_icon("reminded"), do: "hero-envelope"
  defp history_icon("overdue"), do: "hero-exclamation-triangle"

  defp history_text(%{action: "uploaded", page_count: n}),
    do: "Family uploaded the form (#{pages(n)}, both IDs)"

  defp history_text(%{action: "attached"} = entry),
    do:
      "#{who(entry)} attached paper copies (#{pages(entry.page_count)}, both IDs) and marked it complete"

  defp history_text(%{action: "returned"} = entry), do: "#{who(entry)} asked for a new copy"
  defp history_text(%{action: "completed"} = entry), do: "#{who(entry)} marked it complete"
  defp history_text(%{action: "reminded"}), do: "Reminder emailed to the family"
  defp history_text(%{action: "overdue"}), do: "Staff told the form is overdue"

  defp staff_name(%{full_name: name}) when is_binary(name) and name != "", do: name
  defp staff_name(%{email: email}), do: email

  defp who(%{actor: %{full_name: name, role: role}}) when is_binary(name),
    do: "#{name} (#{role})"

  defp who(%{actor: %{email: email}}), do: email
  defp who(_entry), do: "Staff"

  defp pages(1), do: "1 page"
  defp pages(n), do: "#{n || 0} pages"
end
