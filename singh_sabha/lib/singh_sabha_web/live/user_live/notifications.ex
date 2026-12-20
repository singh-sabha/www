defmodule SinghSabhaWeb.UserLive.Notifications do
  alias SinghSabhaWeb.Helpers.Event
  use SinghSabhaWeb, :live_view

  alias SinghSabha.Events
  alias SinghSabha.Events.EventNotifier
  alias SinghSabhaWeb.Helpers.{User, EventType, Timezone, Colour}
  alias SinghSabhaWeb.Components.Modals.ReviewEvent

  @tabs [
    {"requests", "Requests", "hero-inbox"},
    {"awaiting", "Deposit due", "hero-currency-dollar"},
    {"denied", "Denied", "hero-x-circle"}
  ]

  @impl true
  def render(assigns) do
    assigns = assign(assigns, :tabs, @tabs)

    ~H"""
    <div class="mx-auto max-w-3xl space-y-6">
      <div class="space-y-1">
        <h1 class="text-3xl font-semibold tracking-tight">Notifications</h1>
        <p class="text-sm text-base-content/60">
          Booking requests from the sangat, and approved bookings still waiting on a deposit.
        </p>
      </div>

      <nav
        id="notification-tabs"
        class="flex gap-1 overflow-x-auto overflow-y-hidden shadow-[inset_0_-1px_0_var(--color-base-300)]"
        aria-label="Notification lists"
      >
        <.link
          :for={{key, label, icon} <- @tabs}
          patch={tab_path(key)}
          aria-current={@tab == key && "page"}
          class={[
            "flex shrink-0 items-center gap-2 border-b-2 px-3 py-2.5 text-sm transition-colors",
            if(@tab == key,
              do: "border-base-content font-medium text-base-content",
              else: "border-transparent text-base-content/60 hover:text-base-content"
            )
          ]}
        >
          <.icon name={icon} class="hidden size-4 sm:inline-block" />
          {label}
          <span
            :if={@counts[key] > 0}
            class={[
              "rounded-full px-1.5 text-xs tabular-nums",
              if(key == "requests", do: "bg-base-content text-base-100", else: "bg-base-200")
            ]}
          >
            {@counts[key]}
          </span>
        </.link>
      </nav>

      <%= if @rows == [] do %>
        <div class="flex flex-col items-center justify-center gap-2 py-12 text-center">
          <.icon name={empty_icon(@tab)} class="size-10 text-base-content/40" />
          <p class="text-sm text-base-content/60">{empty_text(@tab)}</p>
        </div>
      <% else %>
        <ul
          id={"#{@tab}-list"}
          class="divide-y divide-base-300 overflow-hidden rounded-md border border-base-300"
        >
          <li :for={event <- @rows} id={"#{@tab}-#{event.id}"}>
            <.link
              :if={@tab == "requests"}
              patch={~p"/users/notifications/#{event.id}"}
              class="block transition-colors hover:bg-base-200"
            >
              <.row tab={@tab} event={event} action="Review" />
            </.link>
            <.link
              :if={@tab == "awaiting"}
              navigate={~p"/calendar/#{event.id}"}
              class="block transition-colors hover:bg-base-200"
            >
              <.row tab={@tab} event={event} action="Open" />
            </.link>
            <.row :if={@tab == "denied"} tab={@tab} event={event} />
          </li>
        </ul>
        <p :if={@tab == "denied"} class="text-xs text-base-content/50">
          Showing requests denied in the last 30 days.
        </p>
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

  attr :tab, :string, required: true
  attr :event, :map, required: true
  attr :action, :string, default: nil

  defp row(assigns) do
    ~H"""
    <div class="flex items-center gap-4 p-3 sm:p-4">
      <.date_tile date={row_date(@event)} />

      <div class="min-w-0 flex-1 space-y-1">
        <p class="flex items-center gap-2 font-medium">
          <span class={[
            "size-2 shrink-0 rounded-full",
            Colour.dot_colour(EventType.event_type_to_colour(@event.event_type.display_name))
          ]}>
          </span>
          <span class="truncate">{@event.occasion}</span>
        </p>
        <p class="truncate text-sm text-base-content/60">
          {@event.event_type.display_name}
          <span :if={@event.registrant_full_name}>· {@event.registrant_full_name}</span>
        </p>
        <p class="text-xs text-base-content/50">{row_note(@tab, @event)}</p>
        <p
          :if={@tab == "denied" && @event.denial_reason}
          class="line-clamp-2 border-l-2 border-base-300 pl-2 text-xs text-base-content/70"
        >
          {@event.denial_reason}
        </p>
      </div>

      <span :if={@action} class="btn btn-sm hidden shrink-0 sm:inline-flex">{@action}</span>
      <.icon
        :if={@action}
        name="hero-chevron-right"
        class="size-4 shrink-0 text-base-content/40 sm:hidden"
      />
    </div>
    """
  end

  attr :date, Date, required: true

  # Same square tile as the calendar page header, one size smaller.
  defp date_tile(assigns) do
    ~H"""
    <div class="flex size-12 shrink-0 flex-col overflow-hidden rounded-lg border border-base-300 sm:size-14">
      <p class="flex h-5 w-full items-center justify-center bg-primary text-center text-[10px] font-semibold uppercase text-primary-content sm:h-6 sm:text-xs">
        {Calendar.strftime(@date, "%b")}
      </p>
      <p class="flex w-full flex-1 items-center justify-center text-base font-bold tabular-nums sm:text-lg">
        {@date.day}
      </p>
    </div>
    """
  end

  defp tab_path("requests"), do: ~p"/users/notifications"
  defp tab_path(tab), do: ~p"/users/notifications?#{[tab: tab]}"

  defp row_date(%{start: %DateTime{} = start}),
    do: start |> Timezone.utc_to_local() |> DateTime.to_date()

  defp row_date(event), do: event.requested

  defp row_note("requests", event), do: "Requested #{relative_time(event.inserted_at)}"

  defp row_note("awaiting", event),
    do: "Approved #{relative_time(event.updated_at)} · #{Timezone.time_label(event)}"

  defp row_note("denied", event), do: "Denied #{relative_time(event.denied_at)}"

  defp empty_icon("requests"), do: "hero-inbox"
  defp empty_icon("awaiting"), do: "hero-currency-dollar"
  defp empty_icon("denied"), do: "hero-x-circle"

  defp empty_text("requests"), do: "No booking requests to review"
  defp empty_text("awaiting"), do: "No bookings are waiting on a deposit"
  defp empty_text("denied"), do: "No requests denied in the last 30 days"

  @doc false
  def relative_time(nil), do: ""

  def relative_time(%NaiveDateTime{} = naive),
    do: naive |> DateTime.from_naive!("Etc/UTC") |> relative_time()

  def relative_time(%DateTime{} = datetime) do
    seconds = DateTime.diff(DateTime.utc_now(), datetime)

    cond do
      seconds < 60 -> "just now"
      seconds < 3600 -> plural(div(seconds, 60), "minute") <> " ago"
      seconds < 86_400 -> plural(div(seconds, 3600), "hour") <> " ago"
      seconds < 172_800 -> "yesterday"
      seconds < 30 * 86_400 -> plural(div(seconds, 86_400), "day") <> " ago"
      true -> "on " <> Calendar.strftime(Timezone.utc_to_local(datetime), "%b %-d")
    end
  end

  defp plural(1, unit), do: "1 #{unit}"
  defp plural(n, unit), do: "#{n} #{unit}s"

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(SinghSabha.PubSub, "events")
    end

    socket =
      socket
      |> assign(:page_title, "Notifications")
      |> assign(:tab, "requests")
      |> load_lists()

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :index, params) do
    tab = if params["tab"] in ["awaiting", "denied"], do: params["tab"], else: "requests"

    socket
    |> assign(selected_event: nil, tab: tab)
    |> assign_rows()
  end

  defp apply_action(socket, :review, %{"id" => event_id}) do
    case Event.find_event(event_id, socket.assigns.pending_events) do
      nil ->
        socket
        |> put_flash(:error, "Notification not found.")
        |> push_patch(to: ~p"/users/notifications")

      event ->
        socket
        |> assign(selected_event: event, tab: "requests")
        |> assign_rows()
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
    {:noreply, load_lists(socket)}
  end

  def handle_info({:event_updated, _event}, socket) do
    {:noreply, load_lists(socket)}
  end

  def handle_info({:event_deleted, _event}, socket) do
    {:noreply, load_lists(socket)}
  end

  def handle_info({:put_flash, kind, message}, socket) do
    {:noreply, put_flash(socket, kind, message)}
  end

  defp load_lists(socket) do
    {pending, awaiting, denied} =
      if User.privileged?(socket.assigns.current_scope) do
        {Events.list_events(:pending), Events.list_events(:awaiting_deposit),
         Events.list_denied_events()}
      else
        {[], [], []}
      end

    socket
    |> assign(pending_events: pending, awaiting_events: awaiting, denied_events: denied)
    |> assign(:counts, %{
      "requests" => length(pending),
      "awaiting" => length(awaiting),
      "denied" => length(denied)
    })
    |> assign_rows()
  end

  defp assign_rows(socket) do
    rows =
      case socket.assigns.tab do
        "requests" -> socket.assigns.pending_events
        "awaiting" -> socket.assigns.awaiting_events
        "denied" -> socket.assigns.denied_events
      end

    assign(socket, :rows, rows)
  end
end
