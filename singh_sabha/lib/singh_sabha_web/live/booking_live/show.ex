defmodule SinghSabhaWeb.BookingLive.Show do
  @moduledoc """
  A guest's booking status page, reached from the link in their emails. The
  unguessable token in the URL is the only access check, like the email itself.
  """
  use SinghSabhaWeb, :live_view

  alias SinghSabha.{Events, Payments}
  alias SinghSabhaWeb.Helpers.{CalendarLinks, Colour, EventType, Timezone}

  @impl true
  def render(assigns) do
    ~H"""
    <div class="mx-auto max-w-2xl space-y-6">
      <div class="space-y-1">
        <p class="text-sm text-base-content/60">Booking request</p>
        <h1 class="text-3xl font-semibold tracking-tight">{@event.occasion}</h1>
      </div>

      <div class={["alert", Colour.alert_colour(elem(@status, 1))]}>
        <.icon name={elem(@status, 2)} class="size-5" />
        <div>
          <p class="font-semibold">{elem(@status, 0)}</p>
          <p class="text-sm">{status_message(@event)}</p>
        </div>
      </div>

      <.detail_list>
        <.detail_item icon="hero-tag" label="Type">
          <span class="inline-flex items-center gap-2">
            <span class={[
              "size-2 rounded-full",
              Colour.dot_colour(EventType.event_type_to_colour(@event.event_type.display_name))
            ]}>
            </span>
            {@event.event_type.display_name}
          </span>
        </.detail_item>
        <.detail_item :if={@event.start} icon="hero-clock" label="When">
          {Timezone.datetime_range(@event)}
        </.detail_item>
        <.detail_item :if={!@event.start} icon="hero-calendar" label="Requested">
          {Calendar.strftime(@event.requested, "%A, %B %-d, %Y")}
        </.detail_item>
        <.detail_item icon="hero-map-pin" label="Where">
          {CalendarLinks.location()}
        </.detail_item>
        <.detail_item icon="hero-hashtag" label="Reference">
          {@event.id}
        </.detail_item>
        <.detail_item :if={@event.denial_reason} icon="hero-chat-bubble-left" label="Reason">
          <span class="whitespace-pre-line">{@event.denial_reason}</span>
        </.detail_item>
      </.detail_list>

      <ol class="grid grid-cols-3 gap-2 text-xs">
        <li :for={{label, state} <- steps(@event)} class="space-y-1.5">
          <div class={[
            "h-1 rounded-full",
            state == :done && "bg-base-content",
            state == :current && "bg-base-content/40",
            state in [:todo, :stopped] && "bg-base-300"
          ]}>
          </div>
          <p class={[state in [:todo, :stopped] && "text-base-content/50", "font-medium"]}>
            {label}
          </p>
        </li>
      </ol>

      <div class="flex flex-wrap gap-2">
        <button
          :if={awaiting_payment?(@event)}
          type="button"
          class="btn btn-primary"
          phx-click="pay"
          phx-disable-with="Opening checkout..."
        >
          <.icon name="hero-credit-card" class="size-4" /> Pay deposit
        </button>
        <%= if @event.start && is_nil(@event.denied_at) do %>
          <a
            href={CalendarLinks.google_url(@event, url(~p"/bookings/#{@event.status_token}"))}
            target="_blank"
            rel="noopener noreferrer"
            class="btn border-base-300"
          >
            <.icon name="hero-calendar-days" class="size-4" /> Add to Google Calendar
          </a>
          <a href={~p"/bookings/#{@event.status_token}/event.ics"} class="btn border-base-300">
            <.icon name="hero-arrow-down-tray" class="size-4" /> Apple / Outlook (.ics)
          </a>
        <% end %>
      </div>

      <p class="text-sm text-base-content/60">
        Questions? Email
        <a href="mailto:bookings@singhsabha.net" class="link">bookings@singhsabha.net</a>
        and include reference {@event.id}.
      </p>
    </div>
    """
  end

  @impl true
  def mount(%{"token" => token}, _session, socket) do
    case Events.get_event_by_status_token(token) do
      nil ->
        {:ok,
         socket
         |> put_flash(:error, "We couldn't find that booking. Check the link in your email.")
         |> push_navigate(to: ~p"/")}

      event ->
        if connected?(socket), do: Phoenix.PubSub.subscribe(SinghSabha.PubSub, "events")

        {:ok,
         socket
         |> assign(:page_title, "Booking status")
         |> assign_event(event)}
    end
  end

  @impl true
  def handle_event("pay", _params, socket) do
    event = socket.assigns.event

    with true <- awaiting_payment?(event),
         {:ok, %{url: url}} <- Payments.create_checkout_session(event) do
      {:noreply, redirect(socket, external: url)}
    else
      _ ->
        {:noreply,
         put_flash(socket, :error, "We couldn't open the payment page. Please try again.")}
    end
  end

  @impl true
  def handle_info({event_msg, %{id: id}}, %{assigns: %{event: %{id: id}}} = socket)
      when event_msg in [:event_updated, :event_deleted] do
    case Events.get_event_by_status_token(socket.assigns.event.status_token) do
      nil -> {:noreply, push_navigate(socket, to: ~p"/")}
      event -> {:noreply, assign_event(socket, event)}
    end
  end

  def handle_info(_message, socket), do: {:noreply, socket}

  defp assign_event(socket, event) do
    socket
    |> assign(:event, event)
    |> assign(:status, status(event))
  end

  defp awaiting_payment?(event),
    do: is_nil(event.denied_at) and event.is_verified and not paid_or_free?(event)

  defp paid_or_free?(event),
    do: event.is_deposit_paid or not Payments.deposit_required?(event)

  defp status(%{denied_at: %DateTime{}}), do: {"Not approved", :red, "hero-x-circle"}
  defp status(%{is_verified: false}), do: {"Under review", :yellow, "hero-clock"}

  defp status(event) do
    if paid_or_free?(event),
      do: {"Confirmed", :green, "hero-check-circle"},
      else: {"Approved – deposit due", :yellow, "hero-currency-dollar"}
  end

  defp status_message(%{denied_at: %DateTime{}}),
    do:
      "We're sorry, we can't host this request. If you'd like to talk about other dates, email us."

  defp status_message(%{is_verified: false}),
    do: "We've received your request and will email you once we've confirmed a time."

  defp status_message(event) do
    if paid_or_free?(event),
      do: "Your booking is confirmed. We look forward to seeing you.",
      else: "Your time is set. Pay the deposit to confirm your booking."
  end

  defp steps(event) do
    reviewed =
      cond do
        event.denied_at -> {"Not approved", :stopped}
        event.is_verified -> {"Approved", :done}
        true -> {"Under review", :current}
      end

    paid =
      cond do
        event.denied_at -> {"Deposit", :stopped}
        event.is_verified and paid_or_free?(event) -> {"Confirmed", :done}
        event.is_verified -> {"Deposit due", :current}
        true -> {"Deposit", :todo}
      end

    [{"Received", :done}, reviewed, paid]
  end
end
