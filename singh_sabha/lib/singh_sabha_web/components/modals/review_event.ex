defmodule SinghSabhaWeb.Components.Modals.ReviewEvent do
  use SinghSabhaWeb, :live_component

  alias SinghSabha.Events
  alias SinghSabha.Events.Event
  alias SinghSabhaWeb.Helpers.{Colour, EventType}

  attr :id, :string, required: true
  attr :selected_event, :map, default: nil
  attr :current_scope, :map, default: nil

  def render(assigns) do
    ~H"""
    <div class="contents">
      <.modal_frame on_close={JS.patch(~p"/users/notifications")}>
        <:header>
          <p class="flex items-center gap-2 text-xs font-medium text-base-content/60">
            <span class={[
              "size-2 rounded-full",
              Colour.dot_colour(
                EventType.event_type_to_colour(@selected_event.event_type.display_name)
              )
            ]}>
            </span>
            {@selected_event.event_type.display_name}
          </p>
          <h3 class="text-xl font-semibold leading-tight tracking-tight">
            {@selected_event.occasion}
          </h3>
          <p class="flex items-center gap-1.5 text-sm text-base-content/70">
            <.icon name="hero-calendar" class="size-4 shrink-0" />
            Requested for {Calendar.strftime(@selected_event.requested, "%A, %B %-d, %Y")}
          </p>
        </:header>

        <.form
          :if={@denying?}
          for={%{}}
          as={:deny}
          id="deny-form"
          phx-submit="deny_event"
          phx-target={@myself}
        >
          <.modal_body class="space-y-2">
            <p class="text-sm font-semibold">Deny this request</p>
            <p class="text-sm text-base-content/70">
              {@selected_event.registrant_full_name || "The requester"} will be emailed. A reason is optional, but it helps them choose another date.
            </p>
            <textarea
              name="deny[reason]"
              rows="4"
              maxlength="1000"
              class="textarea w-full"
              placeholder="For example: the hall is booked that weekend. Could you try the following Saturday?"
              phx-mounted={JS.focus()}
            ></textarea>
          </.modal_body>
          <.modal_footer>
            <button type="button" class="btn btn-ghost" phx-click="cancel_deny" phx-target={@myself}>
              Back
            </button>
            <button type="submit" class="btn btn-error" phx-disable-with="Denying...">
              Deny and notify
            </button>
          </.modal_footer>
        </.form>

        <.form
          :if={!@denying?}
          for={@form}
          phx-change="validate"
          phx-submit="approve_event"
          phx-target={@myself}
        >
          <.modal_body class="space-y-6">
            <.detail_list>
              <.detail_item icon="hero-user" label="Organizer">
                {@selected_event.registrant_full_name}
              </.detail_item>
              <.detail_item icon="hero-envelope" label="Contact">
                {Enum.join(
                  Enum.reject(
                    [@selected_event.registrant_email, @selected_event.registrant_phone_number],
                    &(&1 in [nil, ""])
                  ),
                  " · "
                )}
              </.detail_item>
              <.detail_item icon="hero-eye" label="Visibility">
                {if @selected_event.is_public, do: "Public", else: "Private"}
              </.detail_item>
              <.detail_item
                :if={@selected_event.note not in [nil, ""]}
                icon="hero-document-text"
                label="Note"
              >
                <span class="whitespace-pre-line">{@selected_event.note}</span>
              </.detail_item>
            </.detail_list>

            <div>
              <p class="mb-1 text-sm font-semibold">Confirm the time</p>
              <.event_time_fields form={@form} />
            </div>
          </.modal_body>

          <.modal_footer>
            <p :if={!@can_approve?} class="mr-auto text-xs text-base-content/60">
              {if @form[:end].errors == [],
                do: "Set a start and end time to approve.",
                else: "Fix the times above to approve."}
            </p>
            <.button
              type="button"
              class="btn btn-ghost text-error"
              phx-click="start_deny"
              phx-target={@myself}
            >
              Deny
            </.button>
            <.button
              phx-disable-with="Approving..."
              type="submit"
              class="btn btn-primary"
              disabled={!@can_approve?}
            >
              Approve
            </.button>
          </.modal_footer>
        </.form>
      </.modal_frame>
    </div>
    """
  end

  def update(assigns, socket) do
    socket = assign(socket, assigns)
    event = socket.assigns.selected_event

    # Only (re)initialise when the reviewed event changes, so parent re-renders
    # (e.g. new notifications arriving) don't wipe the times being entered.
    if socket.assigns[:form] && socket.assigns[:form_event_id] == event.id do
      {:ok, socket}
    else
      # default to the requested day, 9-10 AM, so the admin only adjusts times
      params =
        case event.requested do
          nil ->
            %{}

          date ->
            %{
              "start" => "#{Date.to_iso8601(date)}T09:00",
              "end" => "#{Date.to_iso8601(date)}T10:00"
            }
        end

      {:ok,
       socket
       |> assign(form_event_id: event.id)
       |> assign(denying?: false)
       |> assign(start_time: params["start"], end_time: params["end"])
       |> assign(can_approve?: params != %{})
       |> assign(form: to_form(Events.change_event(%Event{}, params), as: :approve_event))}
    end
  end

  def handle_event("validate", %{"approve_event" => params}, socket) do
    form =
      %Event{}
      |> Events.change_event(SinghSabhaWeb.Helpers.EventForm.cast_params(params))
      |> to_form(action: :validate, as: :approve_event)

    can_approve? =
      params["start"] not in [nil, ""] and params["end"] not in [nil, ""] and
        form[:end].errors == []

    {:noreply,
     socket
     |> assign(form: form)
     |> assign(start_time: params["start"], end_time: params["end"])
     |> assign(can_approve?: can_approve?)}
  end

  def handle_event("approve_event", %{"approve_event" => params}, socket) do
    send(self(), {:approve_event, socket.assigns.selected_event.id, params})
    {:noreply, socket}
  end

  def handle_event("start_deny", _params, socket), do: {:noreply, assign(socket, denying?: true)}

  def handle_event("cancel_deny", _params, socket),
    do: {:noreply, assign(socket, denying?: false)}

  def handle_event("deny_event", params, socket) do
    reason = get_in(params, ["deny", "reason"])
    send(self(), {:deny_event, socket.assigns.selected_event.id, reason})
    {:noreply, socket}
  end
end
