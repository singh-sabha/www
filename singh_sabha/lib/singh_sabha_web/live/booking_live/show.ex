defmodule SinghSabhaWeb.BookingLive.Show do
  @moduledoc """
  A guest's booking status page, reached from the link in their emails. The
  unguessable token in the URL is the only access check, like the email itself.
  """
  use SinghSabhaWeb, :live_view

  require Logger

  alias SinghSabha.{AnandKaraj, Events, Payments}
  alias SinghSabhaWeb.Helpers.{BookingStatus, CalendarLinks, Colour, EventType, Timezone}

  @impl true
  def render(assigns) do
    ~H"""
    <div class="mx-auto max-w-2xl space-y-6">
      <div class="space-y-1">
        <.link
          :if={back = back_link(@current_scope)}
          id="booking-back"
          navigate={elem(back, 0)}
          class="inline-flex items-center gap-1 text-sm text-base-content/60 hover:text-base-content"
        >
          <.icon name="hero-arrow-left" class="size-4" /> {elem(back, 1)}
        </.link>
        <p :if={!back_link(@current_scope)} class="text-sm text-base-content/60">
          Booking request
        </p>
        <h1 class="text-3xl font-semibold tracking-tight">{@event.occasion}</h1>
      </div>

      <div class={["alert", Colour.alert_colour(elem(@status, 1))]}>
        <.icon name={elem(@status, 2)} class={["size-5", Colour.icon_colour(elem(@status, 1))]} />
        <div>
          <p class="font-semibold">{elem(@status, 0)}</p>
          <p class="text-sm">{status_message(@event)}</p>
        </div>
      </div>

      <figure
        :if={note = changes_note(@event)}
        id="changes-note"
        class="rounded-lg border border-base-300"
      >
        <figcaption class="flex items-center gap-2 border-b border-base-300 px-4 py-3 text-sm font-medium">
          <.icon name="hero-arrow-path" class={["size-4", Colour.icon_colour(:yellow)]} /> What to fix
        </figcaption>
        <blockquote class="space-y-1 px-4 py-3 text-sm text-base-content/80">
          <p :for={line <- String.split(note, ~r/\R+/, trim: true)}>{line}</p>
        </blockquote>
      </figure>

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

      <ol class={[
        "grid gap-2 text-xs",
        if(AnandKaraj.applies?(@event), do: "grid-cols-4", else: "grid-cols-3")
      ]}>
        <li :for={{label, state} <- steps(@event)} class="space-y-1.5">
          <div class={[
            "h-1 rounded-full",
            state == :done && "bg-base-content",
            state == :current && "animate-pulse bg-base-content/40",
            state in [:todo, :stopped] && "bg-base-300"
          ]}>
          </div>
          <p class={[state in [:todo, :stopped] && "text-base-content/50", "font-medium"]}>
            {label}
          </p>
        </li>
      </ol>

      <div class="flex flex-wrap gap-2">
        <.link
          :if={AnandKaraj.stage(@event) == :upload}
          id="complete-form"
          navigate={~p"/bookings/#{@event.status_token}/anand-karaj"}
          class="btn btn-primary"
        >
          <.icon name="hero-arrow-up-tray" class="size-4" />
          {if changes_note(@event), do: "Upload a new copy", else: "Upload booking form"}
        </.link>
        <button
          :if={awaiting_payment?(@event)}
          type="button"
          class="btn btn-primary"
          phx-click="pay"
          phx-disable-with="Opening checkout..."
        >
          <.icon name="hero-credit-card" class="size-4" /> Pay deposit
        </button>
        <%!-- Only a confirmed booking is final enough to put in a calendar. --%>
        <%= if @event.start && is_nil(@event.denied_at) && @event.is_verified && paid_or_free?(@event) do %>
          <a
            href={CalendarLinks.google_url(@event, url(~p"/bookings/#{@event.status_token}"))}
            target="_blank"
            rel="noopener noreferrer"
            class="btn border-base-300"
          >
            <.brand_icon name="google" class="size-4" /> Add to Google Calendar
          </a>
          <a href={~p"/bookings/#{@event.status_token}/event.ics"} class="btn border-base-300">
            <.brand_icon name="apple" class="size-4" /> Apple or Outlook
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
      result ->
        Logger.error("Couldn't open checkout for event #{event.id}: #{inspect(result)}")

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

  defdelegate awaiting_payment?(event), to: BookingStatus
  defdelegate paid_or_free?(event), to: BookingStatus
  defdelegate status(event), to: BookingStatus

  defp status_message(%{denied_at: %DateTime{}}),
    do:
      "We're sorry, we can't host this request. If you'd like to talk about other dates, email us."

  defp status_message(%{is_verified: false}),
    do: "We've received your request and will email you once we've confirmed a time."

  defp status_message(event) do
    form = AnandKaraj.form(event)

    case AnandKaraj.stage(event) do
      :upload when is_binary(form.changes_note) ->
        "We need a new copy of your booking form. Here's what to fix."

      :upload ->
        "Your date is approved. Upload the completed booking form and IDs, then pay the deposit."

      :review ->
        "Thanks, we've received your booking form. We'll email you once it's checked."

      _ ->
        status_message_paid(event)
    end
  end

  defp changes_note(event) do
    with :upload <- AnandKaraj.stage(event),
         %{changes_note: note} when is_binary(note) <- AnandKaraj.form(event) do
      note
    else
      _ -> nil
    end
  end

  defp status_message_paid(event) do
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
        AnandKaraj.form_due?(event) -> {"Deposit", :todo}
        event.is_verified -> {"Deposit due", :current}
        true -> {"Deposit", :todo}
      end

    # Bookings paid before the online form existed skip the form step.
    if AnandKaraj.applies?(event) and
         not (event.is_deposit_paid and is_nil(AnandKaraj.stage(event))),
       do: [{"Received", :done}, reviewed, form_step(event), paid],
       else: [{"Received", :done}, reviewed, paid]
  end

  defp form_step(event) do
    cond do
      event.denied_at -> {"Booking form", :stopped}
      true -> form_step_for(AnandKaraj.stage(event))
    end
  end

  defp form_step_for(:complete), do: {"Form accepted", :done}
  defp form_step_for(:review), do: {"Form being checked", :current}
  defp form_step_for(:upload), do: {"Form due", :current}
  defp form_step_for(nil), do: {"Booking form", :todo}

  # Signed-in visitors came from My bookings (or Notifications, for staff);
  # guests arrive from an email link and have nowhere to go back to.
  defp back_link(%{user: %{}} = scope) do
    if SinghSabhaWeb.Helpers.User.privileged?(scope),
      do: {~p"/users/notifications", "Notifications"},
      else: {~p"/users/bookings", "My bookings"}
  end

  defp back_link(_scope), do: nil
end
