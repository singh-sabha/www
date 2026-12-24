defmodule SinghSabhaWeb.UserLive.Bookings do
  @moduledoc "A signed-in member's own bookings. Staff use Notifications instead."
  use SinghSabhaWeb, :live_view

  @page_size 10

  alias SinghSabha.Events
  alias SinghSabhaWeb.Helpers.{BookingStatus, Colour, EventType, Timezone, User}

  @impl true
  def render(assigns) do
    ~H"""
    <div class="mx-auto max-w-3xl space-y-6">
      <div class="space-y-1">
        <h1 class="text-3xl font-semibold tracking-tight">My Bookings</h1>
        <p class="text-sm text-base-content/60">
          Bookings you've requested, and where each one stands.
        </p>
      </div>

      <.tab_nav
        id="booking-tabs"
        label="Booking lists"
        current={@tab}
        tabs={[
          %{
            key: "upcoming",
            label: "Upcoming",
            icon: "hero-calendar-days",
            path: ~p"/users/bookings",
            count: length(@upcoming)
          },
          %{
            key: "past",
            label: "Past",
            icon: "hero-clock",
            path: ~p"/users/bookings?#{[tab: "past"]}",
            count: length(@past)
          }
        ]}
      />

      <% events = if @tab == "past", do: @past, else: @upcoming %>
      <%= if events == [] do %>
        <div class="flex flex-col items-center justify-center gap-2 py-12 text-center">
          <.icon name="hero-calendar-days" class="size-10 text-base-content/40" />
          <p class="text-sm text-base-content/60">
            {if @tab == "past", do: "No past bookings yet.", else: "No upcoming bookings."}
          </p>
          <.link :if={@tab == "upcoming"} navigate={~p"/calendar/new"} class="link text-sm">
            Book an event
          </.link>
        </div>
      <% else %>
        <.event_list id={"#{@tab}-events"} events={Enum.take(events, @shown)} />
        <div :if={length(events) > @shown} class="flex justify-center">
          <button type="button" class="btn btn-sm border-base-300" phx-click="show_more">
            Show more <span class="text-base-content/60">({length(events) - @shown})</span>
          </button>
        </div>
      <% end %>
    </div>
    """
  end

  attr :id, :string, required: true
  attr :events, :list, required: true

  defp event_list(assigns) do
    ~H"""
    <section>
      <ul id={@id} class="divide-y divide-base-300 overflow-hidden rounded-md border border-base-300">
        <li :for={event <- @events} id={"my-event-#{event.id}"}>
          <.link
            :if={link = event_link(event)}
            navigate={link}
            class="block transition-colors hover:bg-base-200"
          >
            <.row event={event} />
          </.link>
          <.row :if={!event_link(event)} event={event} />
        </li>
      </ul>
    </section>
    """
  end

  attr :event, :map, required: true

  defp row(assigns) do
    assigns =
      assign(assigns,
        status: BookingStatus.status(assigns.event),
        pulse: BookingStatus.in_progress?(assigns.event)
      )

    ~H"""
    <div class="flex items-center gap-4 p-3 sm:p-4">
      <.date_tile date={event_date(@event)} />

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
          {@event.event_type.display_name} · {when_label(@event)}
        </p>
        <.status_badge status={@status} pulse={@pulse} class="sm:hidden" />
      </div>

      <.status_badge status={@status} pulse={@pulse} class="hidden sm:inline-flex" />
    </div>
    """
  end

  attr :status, :any, required: true
  attr :pulse, :boolean, default: false
  attr :class, :string, default: nil

  # In-progress statuses ping like the live-stream dot.
  defp status_badge(assigns) do
    ~H"""
    <span class={["badge badge-sm shrink-0 gap-1.5 border-base-300 bg-base-100", @class]}>
      <span class="relative flex size-1.5 shrink-0">
        <span
          :if={@pulse}
          class={[
            "absolute inline-flex size-full animate-ping rounded-full opacity-75",
            Colour.dot_colour(elem(@status, 1))
          ]}
        >
        </span>
        <span class={[
          "relative inline-flex size-full rounded-full",
          Colour.dot_colour(elem(@status, 1))
        ]}>
        </span>
      </span>
      {elem(@status, 0)}
    </span>
    """
  end

  @impl true
  def mount(_params, _session, socket) do
    if User.privileged?(socket.assigns.current_scope),
      do: {:ok, redirect(socket, to: ~p"/users/notifications")},
      else: mount_member(socket)
  end

  defp mount_member(socket) do
    if connected?(socket), do: Phoenix.PubSub.subscribe(SinghSabha.PubSub, "events")

    {:ok, socket |> assign(page_title: "My Bookings", shown: @page_size) |> load_events()}
  end

  @impl true
  def handle_params(params, _url, socket) do
    tab = if params["tab"] == "past", do: "past", else: "upcoming"
    {:noreply, assign(socket, tab: tab, shown: @page_size)}
  end

  @impl true
  def handle_event("show_more", _params, socket),
    do: {:noreply, update(socket, :shown, &(&1 + @page_size))}

  # Any event change might be one of ours (approved, paid, edited).
  @impl true
  def handle_info(_message, socket), do: {:noreply, load_events(socket)}

  defp load_events(socket) do
    today = Timezone.local() |> DateTime.now!() |> DateTime.to_date()

    {upcoming, past} =
      socket.assigns.current_scope.user
      |> Events.list_user_events()
      |> Enum.split_with(&(Date.compare(event_date(&1), today) != :lt))

    assign(socket,
      upcoming: Enum.sort_by(upcoming, &event_date/1, Date),
      past: Enum.sort_by(past, &event_date/1, {:desc, Date})
    )
  end

  # Guest bookings have a status page; other events open on the calendar.
  defp event_link(%{status_token: token}) when is_binary(token), do: ~p"/bookings/#{token}"
  defp event_link(%{denied_at: nil, start: %DateTime{}} = event), do: ~p"/calendar/#{event.id}"
  defp event_link(_event), do: nil

  defp event_date(%{start: %DateTime{} = start}),
    do: start |> Timezone.utc_to_local() |> DateTime.to_date()

  defp event_date(event), do: event.requested

  defp when_label(%{start: %DateTime{}} = event), do: Timezone.time_label(event)
  defp when_label(%{denied_at: %DateTime{}}), do: "Requested date"
  defp when_label(_event), do: "Time to be confirmed"
end
