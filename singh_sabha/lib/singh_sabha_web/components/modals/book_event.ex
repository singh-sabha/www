defmodule SinghSabhaWeb.Components.Modals.BookEvent do
  use SinghSabhaWeb, :live_component

  alias SinghSabha.Events.{Event, EventNotifier}
  alias SinghSabha.{Events, Turnstile}

  attr :origin_path, :string, required: true
  attr :id, :string, required: true
  attr :event_types, :list, required: true
  attr :requested_date, :string, default: nil
  attr :current_scope, :map, default: nil

  def render(assigns) do
    ~H"""
    <div class="contents">
      <.modal_frame
        title="Book an event"
        subtitle="Tell us about your event. We'll confirm the time by email once it's reviewed."
        on_close={JS.patch(@origin_path)}
      >
        <.form
          for={@form}
          phx-change="validate_event"
          phx-submit="book_event"
          phx-target={@myself}
        >
          <.modal_body class="space-y-6">
            <section class="space-y-1">
              <h4 class="text-sm font-semibold">Your event</h4>
              <p class="mb-2 text-xs text-base-content/60">
                Pick the day you'd like. We'll confirm the exact time with you.
              </p>
              <div class="grid grid-cols-1 gap-x-4 sm:grid-cols-2">
                <.input
                  field={@form[:type]}
                  type="select"
                  label="Type"
                  options={Enum.map(@event_types, &{&1.display_name, &1.id})}
                  prompt="Select an event type"
                  required
                />
                <.input
                  field={@form[:requested]}
                  type="date"
                  label="Preferred date"
                  min={
                    Date.to_iso8601(
                      SinghSabha.Events.earliest_request_date(anand_karaj?(@form, @event_types))
                    )
                  }
                  required
                />
              </div>
              <.input
                field={@form[:occasion]}
                type="text"
                placeholder="For example, Sukhmani Sahib for baby Jasleen"
                label="Occasion"
                required
              />
              <div
                :if={anand_karaj?(@form, @event_types)}
                id="anand-karaj-guidance"
                class="alert mb-3 items-start border-base-300 bg-base-200/60 text-sm"
              >
                <.icon name="hero-information-circle" class="size-5 shrink-0" />
                <div>
                  <p class="font-medium">Planning an Anand Karaj</p>
                  <ul class="mt-1 list-disc space-y-0.5 pl-4 text-base-content/70">
                    <li>Choose a date at least 4 weeks away.</li>
                    <li>
                      Once we approve the date, you'll fill in the
                      <a href={SinghSabha.AnandKaraj.pdf_path()} target="_blank" class="link">
                        booking form
                      </a>
                      and upload it with the bride's and groom's ID.
                    </li>
                    <li>After we've checked the form, you pay the deposit online.</li>
                  </ul>
                </div>
              </div>
              <.input
                field={@form[:note]}
                type="textarea"
                label="Notes"
                placeholder="Add any notes or requests, for example, requesting an evening or afternoon Langar"
                rows="3"
              />
              <.input
                field={@form[:is_public]}
                type="checkbox"
                label="Show it on the public calendar"
              />
            </section>

            <section class="space-y-1 border-t border-base-300 pt-6">
              <h4 class="text-sm font-semibold">Your details</h4>
              <p class="mb-2 text-xs text-base-content/60">
                We'll email you a link to follow your booking.
              </p>
              <.input
                field={@form[:registrant_full_name]}
                type="text"
                placeholder="Add full name"
                label="Full name"
                required
              />
              <div class="grid grid-cols-1 gap-x-4 sm:grid-cols-2">
                <.input
                  field={@form[:registrant_email]}
                  type="email"
                  placeholder="Add email"
                  label="Email"
                  required
                />
                <.input
                  field={@form[:registrant_phone_number]}
                  type="tel"
                  placeholder="Add phone number"
                  label="Phone number"
                  required
                />
              </div>
              <.turnstile
                :if={!signed_in?(@current_scope)}
                id="book-event-turnstile"
                action="booking"
                class="mt-2"
                error={@turnstile_error}
              />
            </section>
          </.modal_body>

          <.modal_footer>
            <.button type="button" class="btn btn-ghost" phx-click={JS.patch(@origin_path)}>
              Cancel
            </.button>
            <.button phx-disable-with="Sending request..." class="btn btn-primary">
              Send request
            </.button>
          </.modal_footer>
        </.form>
      </.modal_frame>
    </div>
    """
  end

  def update(assigns, socket) do
    # This gets populated when a user clicks on a gutter in week/day views
    init_params =
      case Map.fetch(assigns, :requested_date) do
        {:ok, date} -> %{"requested" => Date.to_iso8601(date)}
        :error -> %{}
      end

    init_params =
      case Map.get(assigns, :selected_type) do
        nil -> init_params
        type -> Map.put(init_params, "type", type)
      end

    init_params =
      prefill_registrant(init_params, socket.assigns[:current_scope] || assigns[:current_scope])

    socket = socket |> assign(assigns) |> assign_new(:turnstile_error, fn -> nil end)

    # Only (re)build the form on first render or when opened with new defaults,
    # so parent re-renders don't wipe what the user has typed.
    if is_nil(socket.assigns[:form]) or Map.has_key?(assigns, :selected_type) do
      {:ok,
       assign(socket,
         form: to_form(Events.change_event(%Event{}, init_params), as: :book_event)
       )}
    else
      {:ok, socket}
    end
  end

  def handle_event("validate_event", %{"book_event" => params}, socket) do
    form =
      %Event{}
      |> Events.guest_change_event(params)
      |> to_form(action: :validate, as: :book_event)

    {:noreply, assign(socket, form: form)}
  end

  def handle_event("book_event", %{"book_event" => event_params} = params, socket) do
    if signed_in?(socket.assigns.current_scope) do
      book(socket, event_params)
    else
      case Turnstile.verify_params(params) do
        :ok ->
          book(socket, event_params)

        {:error, message} ->
          form =
            %Event{}
            |> Events.guest_change_event(event_params)
            |> to_form(as: :book_event)

          {:noreply,
           socket
           |> assign(form: form, turnstile_error: message)
           |> push_event("turnstile:reset", %{})}
      end
    end
  end

  defp book(socket, params) do
    case Events.book_event(params, current_user(socket.assigns.current_scope)) do
      {:ok, event} ->
        Phoenix.PubSub.broadcast(
          SinghSabha.PubSub,
          "events",
          {:event_created, event}
        )

        EventNotifier.event_confirmation(event)
        EventNotifier.admin_notification(event)

        # The booking page shows what happens next and stays up to date.
        {:noreply,
         socket
         |> put_flash(:success, "Request sent. We've emailed you a link to this page.")
         |> push_navigate(to: ~p"/bookings/#{event.status_token}")}

      {:error, %Ecto.Changeset{} = changeset} ->
        # A failed save used up the Turnstile token; get a fresh one for the retry.
        {:noreply,
         socket
         |> assign(form: to_form(changeset, as: :book_event), turnstile_error: nil)
         |> push_event("turnstile:reset", %{})}
    end
  end

  defp current_user(%{user: user}), do: user
  defp current_user(_scope), do: nil

  defp signed_in?(%{user: user}) when not is_nil(user), do: true
  defp signed_in?(_scope), do: false

  # Logged-in users shouldn't have to retype their name, email, or the phone
  # number from their last booking.
  defp prefill_registrant(params, %{user: user}) when not is_nil(user) do
    params
    |> Map.put_new("registrant_full_name", user.full_name)
    |> Map.put_new("registrant_email", user.email)
    |> Map.put_new_lazy("registrant_phone_number", fn -> Events.last_phone_number(user) end)
  end

  defp prefill_registrant(params, _scope), do: params

  defp anand_karaj?(form, event_types) do
    selected = to_string(form[:type].value)
    Enum.any?(event_types, &(&1.display_name == "Anand Karaj" and to_string(&1.id) == selected))
  end
end
