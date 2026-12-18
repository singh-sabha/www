defmodule SinghSabhaWeb.Components.Modals.ReviewEvent do
  use SinghSabhaWeb, :live_component

  alias SinghSabha.Events
  alias SinghSabha.Events.Event

  attr :id, :string, required: true
  attr :selected_event, :map, default: nil
  attr :current_scope, :map, default: nil

  def render(assigns) do
    ~H"""
    <div class="modal-box max-w-xl">
      <.button
        type="button"
        class="btn btn-sm btn-circle btn-ghost absolute right-2 top-2"
        phx-click={JS.patch(~p"/users/notifications")}
      >
        <.icon name="hero-x-mark" class="size-4" />
      </.button>

      <h3 class="font-bold text-lg">{@selected_event.occasion}</h3>

      <div class="space-y-2 mt-4">
        <div class="flex items-start gap-2">
          <.icon name="hero-user" class="mt-1 size-4 shrink-0" />
          <div>
            <p class="text-sm font-medium">Organizer</p>
            <p class="text-sm text-base-content/70">{@selected_event.registrant_full_name}</p>
          </div>
        </div>

        <div class="flex items-start gap-2">
          <.icon name="hero-tag" class="mt-1 size-4 shrink-0" />
          <div>
            <p class="text-sm font-medium">Event Type</p>
            <p class="text-sm text-base-content/70">{@selected_event.event_type.display_name}</p>
          </div>
        </div>

        <div class="flex items-start gap-2">
          <.icon name="hero-calendar" class="mt-1 size-4 shrink-0" />
          <div>
            <p class="text-sm font-medium">Date</p>
            <p class="text-base-content/70 text-sm mt-1">
              {Calendar.strftime(@selected_event.requested, "%B %-d, %Y")}
            </p>
          </div>
        </div>

        <div class="flex items-start gap-2">
          <.icon name="hero-envelope" class="mt-1 size-4 shrink-0" />
          <div>
            <p class="text-sm font-medium">Contact</p>
            <p class="text-sm text-base-content/70">
              {Enum.join(
                Enum.reject(
                  [@selected_event.registrant_email, @selected_event.registrant_phone_number],
                  &(is_nil(&1) or &1 == "")
                ),
                " · "
              )}
            </p>
          </div>
        </div>

        <div class="flex items-start gap-2">
          <.icon name="hero-eye" class="mt-1 size-4 shrink-0" />
          <div>
            <p class="text-sm font-medium">Visibility</p>
            <p class="text-sm text-base-content/70">
              {if @selected_event.is_public, do: "Public", else: "Private"}
            </p>
          </div>
        </div>

        <%= if @selected_event.note do %>
          <div class="flex items-start gap-2">
            <.icon name="hero-document-text" class="mt-1 size-4 shrink-0" />
            <div>
              <p class="text-sm font-medium">Note</p>
              <p class="text-sm text-base-content/70">{@selected_event.note}</p>
            </div>
          </div>
        <% end %>
      </div>

      <div class="border-t border-base-300 my-4" />

      <.form
        for={@form}
        phx-change="validate"
        phx-submit="approve_event"
        phx-target={@myself}
      >
        <.event_time_fields form={@form} />

        <div class="modal-action">
          <.button
            phx-disable-with="Approving..."
            type="submit"
            class={[
              "btn btn-success",
              if(@can_approve?, do: "btn", else: "btn-disabled")
            ]}
            disabled={!@can_approve?}
          >
            Approve
          </.button>
          <.button
            phx-disable-with="Denying..."
            type="button"
            class="btn btn-error"
            data-confirm="Deny this request? The event will be removed and the organizer will be notified."
            phx-click="deny_event"
            phx-value-event-id={@selected_event.id}
            phx-target={@myself}
          >
            Deny
          </.button>
        </div>
        <p :if={!@can_approve?} class="mt-2 text-right text-xs text-base-content/60">
          {if @form[:end].errors == [],
            do: "Set a start and end time to approve.",
            else: "Fix the times above to approve."}
        </p>
      </.form>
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

  def handle_event("deny_event", %{"event-id" => event_id}, socket) do
    send(self(), {:deny_event, event_id})
    {:noreply, socket}
  end
end
