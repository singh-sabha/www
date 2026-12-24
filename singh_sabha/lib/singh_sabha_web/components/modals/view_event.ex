defmodule SinghSabhaWeb.Components.Modals.ViewEvent do
  use SinghSabhaWeb, :live_component

  alias SinghSabha.{AnandKaraj, Payments}

  alias SinghSabhaWeb.Helpers.{
    CalendarLinks,
    EventType,
    Timezone,
    User,
    Path,
    Colour
  }

  attr :origin_path, :map, required: true
  attr :id, :string, required: true
  attr :selected_event, :map, default: nil
  attr :current_scope, :map, default: nil

  @impl true
  def render(assigns) do
    event = assigns.selected_event

    assigns =
      assigns
      |> assign(:type_colour, EventType.event_type_to_colour(event.event_type.display_name))
      |> assign(:status, status(event))

    ~H"""
    <div class="contents">
      <.modal_frame on_close={JS.patch(Path.calendar(@origin_path))}>
        <:header>
          <p class="flex items-center gap-2 text-xs font-medium text-base-content/60">
            <span class={["size-2 rounded-full", Colour.dot_colour(@type_colour)]}></span>
            {@selected_event.event_type.display_name}
          </p>
          <h3 class="text-xl font-semibold leading-tight tracking-tight">
            {@selected_event.occasion}
          </h3>
          <p class="flex items-center gap-1.5 text-sm text-base-content/70">
            <.icon name="hero-clock" class="size-4 shrink-0" />
            {Timezone.datetime_range(@selected_event)}
          </p>
          <div :if={User.privileged?(@current_scope)} class="flex flex-wrap gap-2 pt-2">
            <span class={["badge badge-sm gap-1.5", Colour.neutral_colour()]}>
              <span class={["size-1.5 rounded-full", Colour.dot_colour(elem(@status, 1))]}></span>
              {elem(@status, 0)}
            </span>
            <span class={["badge badge-sm gap-1.5", Colour.neutral_colour()]}>
              <.icon
                name={if @selected_event.is_public, do: "hero-eye", else: "hero-eye-slash"}
                class="size-3"
              />
              {if @selected_event.is_public, do: "Public", else: "Private"}
            </span>
          </div>
        </:header>

        <.modal_body class="space-y-4">
          <div
            :if={@selected_event.is_verified && !@selected_event.is_deposit_paid}
            class={[
              "alert flex flex-col items-stretch gap-3",
              Colour.alert_colour(:yellow)
            ]}
          >
            <div class="flex items-start gap-3">
              <.icon name="hero-currency-dollar" class="size-5 shrink-0" />
              <span :if={AnandKaraj.stage(@selected_event) == :upload}>
                Waiting on the signed booking form. The link was sent to {@selected_event.registrant_email}.
              </span>
              <span :if={AnandKaraj.stage(@selected_event) == :review}>
                The family uploaded their booking form. It needs checking before the deposit.
              </span>
              <span :if={!AnandKaraj.form_due?(@selected_event)}>
                Awaiting the deposit.<%= if @selected_event.registrant_email do %>
                  The payment link was sent to {@selected_event.registrant_email}.
                <% end %>
              </span>
            </div>
            <div :if={User.privileged?(@current_scope)} class="flex flex-wrap gap-2 pl-8">
              <button
                :if={@selected_event.registrant_email && Payments.deposit_required?(@selected_event)}
                type="button"
                class="btn btn-sm border-base-300"
                phx-click="resend_payment_link"
                phx-value-event-id={@selected_event.id}
                phx-disable-with="Sending..."
              >
                Resend link
              </button>
              <button
                type="button"
                class="btn btn-sm border-base-300"
                phx-click="mark_deposit_paid"
                phx-value-event-id={@selected_event.id}
                data-confirm="Mark the deposit as paid? Use this for cash or e-transfer payments."
              >
                Mark paid
              </button>
            </div>
          </div>

          <.link
            :if={User.privileged?(@current_scope) && AnandKaraj.stage(@selected_event)}
            id="view-anand-karaj-form"
            navigate={~p"/users/anand-karaj/#{@selected_event.id}"}
            class="flex items-center justify-between rounded-md border border-base-300 p-3 text-sm transition-colors hover:bg-base-200"
          >
            <span class="flex items-center gap-2">
              <.icon name="hero-document-check" class="size-5" />
              Booking form · {form_stage_label(AnandKaraj.stage(@selected_event))}
            </span>
            <span class="flex items-center gap-1 text-base-content/60">
              View <.icon name="hero-chevron-right" class="size-4" />
            </span>
          </.link>

          <.detail_list>
            <.detail_item icon="hero-user" label="Organizer">
              <%= if @selected_event.registrant_full_name && (User.privileged?(@current_scope) or @selected_event.is_public) do %>
                {@selected_event.registrant_full_name}
              <% else %>
                <span class="inline-flex items-center gap-1">
                  <.icon name="hero-check-badge" class="size-4" /> Gurdwara Singh Sabha
                </span>
              <% end %>
            </.detail_item>

            <.detail_item
              :if={
                User.privileged?(@current_scope) &&
                  (@selected_event.registrant_email || @selected_event.registrant_phone_number)
              }
              icon="hero-envelope"
              label="Contact"
            >
              {Enum.join(
                Enum.reject(
                  [@selected_event.registrant_email, @selected_event.registrant_phone_number],
                  &(&1 in [nil, ""])
                ),
                " · "
              )}
            </.detail_item>

            <.detail_item
              :if={@selected_event.note not in [nil, ""]}
              icon="hero-document-text"
              label="Note"
            >
              <span class="whitespace-pre-line">{@selected_event.note}</span>
            </.detail_item>
          </.detail_list>

          <div :if={@selected_event.start} class="flex flex-wrap items-center gap-x-3 gap-y-1 text-sm">
            <span class="text-base-content/60">Add to calendar:</span>
            <a
              href={
                CalendarLinks.google_url(@selected_event, url(~p"/calendar/#{@selected_event.id}"))
              }
              target="_blank"
              rel="noopener noreferrer"
              class="link link-hover inline-flex items-center gap-1"
            >
              <.brand_icon name="google" class="size-3.5" /> Google
            </a>
            <a
              href={~p"/calendar/#{@selected_event.id}/event.ics"}
              class="link link-hover inline-flex items-center gap-1"
            >
              <.brand_icon name="apple" class="size-3.5" /> Apple / Outlook
            </a>
          </div>
        </.modal_body>

        <.modal_footer :if={User.privileged?(@current_scope)}>
          <.button
            type="button"
            class="btn btn-ghost text-error"
            data-confirm={"Delete \"#{@selected_event.occasion}\"? This can't be undone."}
            phx-click="delete_event"
            phx-value-event-id={@selected_event.id}
          >
            <.icon name="hero-trash" class="size-4" /> Delete
          </.button>
          <.link patch={Path.calendar(@origin_path, action: {:edit, @selected_event.id})}>
            <.button type="button" class="btn btn-primary">
              <.icon name="hero-pencil-square" class="size-4" /> Edit
            </.button>
          </.link>
        </.modal_footer>
      </.modal_frame>
    </div>
    """
  end

  defp status(%{is_verified: false}), do: {"Pending approval", :red}
  defp status(%{is_deposit_paid: false}), do: {"Awaiting payment", :yellow}
  defp status(_event), do: {"Confirmed", :green}

  @impl true
  def update(assigns, socket) do
    {:ok, assign(socket, assigns)}
  end

  defp form_stage_label(:upload), do: "waiting on the family"
  defp form_stage_label(:review), do: "ready to check"
  defp form_stage_label(:complete), do: "complete"
end
