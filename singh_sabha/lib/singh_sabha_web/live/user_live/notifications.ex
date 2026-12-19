defmodule SinghSabhaWeb.UserLive.Notifications do
  alias SinghSabhaWeb.Helpers.Event
  use SinghSabhaWeb, :live_view

  alias SinghSabha.Events
  alias SinghSabha.Events.EventNotifier
  alias SinghSabhaWeb.Helpers.{User, EventType, Timezone, Colour}
  alias SinghSabhaWeb.Components.Modals.ReviewEvent

  @impl true
  def render(assigns) do
    ~H"""
    <div class="mx-auto max-w-4xl space-y-6">
      <h1 class="text-3xl font-semibold tracking-tight">Notifications</h1>

      <%= if length(@pending_events) == 0 do %>
        <div class="flex flex-col items-center justify-center gap-2 rounded-box pt-8">
          <.icon name="hero-bell-slash" class="size-10 text-base-content/70" />
          <p class="text-sm text-base-content/60">No pending notifications</p>
        </div>
      <% else %>
        <div class="hidden overflow-hidden rounded-md border border-base-300 md:block">
          <table id="pending-requests-table" class="table">
            <thead>
              <tr class="text-xs text-base-content/60">
                <th>Event</th>
                <th>Type</th>
                <th>Requested for</th>
                <th>Requester</th>
                <th>Submitted</th>
                <th class="w-8"><span class="sr-only">Open</span></th>
              </tr>
            </thead>
            <tbody>
              <tr
                :for={event <- @pending_events}
                id={"pending-#{event.id}"}
                class="cursor-pointer transition-colors hover:bg-base-200"
                phx-click={JS.patch(~p"/users/notifications/#{event.id}")}
              >
                <td class="max-w-56">
                  <.link
                    patch={~p"/users/notifications/#{event.id}"}
                    class="flex min-w-0 items-center gap-2 font-medium"
                  >
                    <span class={[
                      "size-2 shrink-0 rounded-full",
                      Colour.dot_colour(EventType.event_type_to_colour(event.event_type.display_name))
                    ]}>
                    </span>
                    <span class="truncate">{event.occasion}</span>
                  </.link>
                </td>
                <td class="text-base-content/70">{event.event_type.display_name}</td>
                <td class="whitespace-nowrap tabular-nums">
                  {Calendar.strftime(event.requested, "%a, %b %-d, %Y")}
                </td>
                <td class="text-base-content/70">{event.registrant_full_name || "—"}</td>
                <td class="whitespace-nowrap text-base-content/60 tabular-nums">
                  {Calendar.strftime(event.inserted_at, "%b %-d")}
                </td>
                <td>
                  <.icon name="hero-chevron-right" class="size-4 text-base-content/40" />
                </td>
              </tr>
            </tbody>
          </table>
        </div>

        <div class="space-y-2 md:hidden">
          <%= for event <- @pending_events do %>
            <% colour = EventType.event_type_to_colour(event.event_type.display_name) %>
            <.link patch={~p"/users/notifications/#{event.id}"} class="block">
              <div class={[
                "flex select-none items-center justify-between gap-3 rounded-md border p-3 text-sm transition-colors cursor-pointer",
                Colour.event_colour()
              ]}>
                <div class="flex flex-col gap-1 min-w-0">
                  <p class="font-medium truncate">
                    <span class="inline-flex max-w-full items-center gap-1.5">
                      <span class={["size-2 shrink-0 rounded-full", Colour.dot_colour(colour)]}>
                      </span>
                      {event.occasion}
                    </span>
                  </p>
                  <div class="flex items-center gap-1.5">
                    <.icon name="hero-calendar" class="size-3 shrink-0 text-base-content/70" />
                    <p class="text-xs text-base-content/60 truncate">
                      {Calendar.strftime(event.requested, "%a, %b %-d, %Y")}
                      <span :if={event.registrant_full_name}>
                        · {event.registrant_full_name}
                      </span>
                    </p>
                  </div>
                  <div class="flex items-center gap-1.5">
                    <.icon name="hero-tag" class="size-3 shrink-0 text-base-content/70" />
                    <p class="text-xs text-base-content/60 truncate">
                      {event.event_type.display_name}
                    </p>
                  </div>
                </div>
                <.icon name="hero-chevron-right" class="size-4 shrink-0 text-base-content/40" />
              </div>
            </.link>
          <% end %>
        </div>
      <% end %>

      <dialog
        :if={@live_action == :review}
        phx-window-keydown={JS.patch(~p"/users/notifications")}
        phx-key="escape"
        class="modal modal-open overflow-y-auto"
      >
        <.live_component
          module={ReviewEvent}
          id="review_event_modal"
          selected_event={@selected_event}
          current_scope={@current_scope}
        />
      </dialog>
    </div>
    """
  end

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(SinghSabha.PubSub, "events")
    end

    socket =
      socket
      |> assign(:page_title, "Notifications")
      |> load_pending_events()

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :index, _params) do
    assign(socket, :selected_event, nil)
  end

  defp apply_action(socket, :review, %{"id" => event_id}) do
    case Event.find_event(event_id, socket.assigns.pending_events) do
      nil ->
        socket
        |> put_flash(:error, "Notification not found.")
        |> push_patch(to: ~p"/users/notifications")

      event ->
        assign(socket, :selected_event, event)
    end
  end

  @impl true
  def handle_info({:approve_event, event_id, params}, socket) do
    event = Event.find_event(event_id, socket.assigns.pending_events)

    # Types without a deposit (e.g. funerals) are confirmed straight away.
    params =
      params
      |> Map.put("is_verified", true)
      |> Map.put("is_deposit_paid", not SinghSabha.Payments.deposit_required?(event))
      |> Timezone.convert_datetime_params()

    case Events.update_event(event, params) do
      {:ok, updated_event} ->
        Phoenix.PubSub.broadcast(SinghSabha.PubSub, "events", {:event_updated, updated_event})
        socket = push_patch(socket, to: ~p"/users/notifications")

        case EventNotifier.event_approved(updated_event) do
          {:error, _reason} ->
            {:noreply,
             put_flash(
               socket,
               :warning,
               "Event approved, but the payment link email could not be sent."
             )}

          _ ->
            {:noreply, put_flash(socket, :success, "Event approved successfully!")}
        end

      {:error, _} ->
        {:noreply,
         socket
         |> push_patch(to: ~p"/users/notifications")
         |> put_flash(:error, "Could not approve event. Please try again later.")}
    end
  end

  def handle_info({:deny_event, event_id, reason}, socket) do
    event = Event.find_event(to_string(event_id), socket.assigns.pending_events)

    case Events.deny_event(event, reason) do
      {:ok, denied} ->
        Phoenix.PubSub.broadcast(SinghSabha.PubSub, "events", {:event_deleted, denied})
        EventNotifier.event_denied(denied)

        {:noreply,
         socket
         |> push_patch(to: ~p"/users/notifications")
         |> put_flash(:success, "Event denied successfully!")}

      {:error, _} ->
        {:noreply,
         socket
         |> push_patch(to: ~p"/users/notifications")
         |> put_flash(:error, "Could not deny event. Please try again later.")}
    end
  end

  def handle_info({:event_created, _event}, socket) do
    {:noreply, load_pending_events(socket)}
  end

  def handle_info({:event_updated, _event}, socket) do
    {:noreply, load_pending_events(socket)}
  end

  def handle_info({:event_deleted, _event}, socket) do
    {:noreply, load_pending_events(socket)}
  end

  def handle_info({:put_flash, kind, message}, socket) do
    {:noreply, put_flash(socket, kind, message)}
  end

  defp load_pending_events(socket) do
    case User.privileged?(socket.assigns.current_scope) do
      true -> assign(socket, :pending_events, Events.list_events(:pending))
      false -> assign(socket, :pending_events, [])
    end
  end
end
