defmodule SinghSabhaWeb.Components.Modals.ViewEvent do
  use SinghSabhaWeb, :live_component

  alias SinghSabhaWeb.Helpers.{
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
    ~H"""
    <div class="modal-box">
      <.button
        type="button"
        class="btn btn-sm btn-circle btn-ghost absolute right-2 top-2"
        phx-click={JS.patch(Path.calendar(@origin_path))}
      >
        <.icon name="hero-x-mark" class="size-4" />
      </.button>

      <h3 class="font-bold text-lg">{@selected_event.occasion}</h3>

      <div class="space-y-4 mt-4">
        <%= if @selected_event.is_verified && !@selected_event.is_deposit_paid do %>
          <div class={["mt-4 alert", Colour.alert_colour(:yellow)]}>
            <.icon name="hero-currency-dollar" class="size-5" />
            <span>
              Awaiting payment from organizer.<%= if @selected_event.registrant_email do %>
                Payment link sent to {@selected_event.registrant_email}
              <% end %>
            </span>
          </div>
        <% end %>

        <div class="flex items-start gap-2">
          <.icon name="hero-user" class="mt-1 size-4 shrink-0" />
          <div>
            <p class="text-sm font-medium">Organizer</p>
            <p class="text-sm text-base-content/70">
              <%= if @selected_event.registrant_full_name && (User.privileged?(@current_scope) or @selected_event.is_public) do %>
                {@selected_event.registrant_full_name}
              <% else %>
                <span class="flex items-center gap-1">
                  <.icon name="hero-check-badge" class="size-4 bg-info" /> Gurdwara Singh Sabha
                </span>
              <% end %>
            </p>
          </div>
        </div>

        <div class="flex items-start gap-2">
          <.icon name="hero-tag" class="mt-1 size-4 shrink-0" />
          <div>
            <p class="text-sm font-medium">Event Type</p>
            <p class="text-sm text-base-content/70">
              {@selected_event.event_type.display_name}
            </p>
          </div>
        </div>

        <div class="flex items-start gap-2">
          <.icon name="hero-clock" class="mt-1 size-4 shrink-0" />
          <div>
            <p class="text-sm font-medium">Time</p>
            <p class="text-sm text-base-content/70">
              {Timezone.datetime_range(@selected_event)}
            </p>
          </div>
        </div>

        <%= if @selected_event.note do %>
          <div class="flex items-start gap-2">
            <.icon name="hero-document-text" class="mt-1 size-4 shrink-0" />
            <div>
              <p class="text-sm font-medium">Note</p>
              <p class="text-sm text-base-content/70">
                {@selected_event.note}
              </p>
            </div>
          </div>
        <% end %>

        <%= if User.privileged?(@current_scope) do %>
          <div class="flex items-start gap-2">
            <.icon name="hero-flag" class="mt-1 size-4 shrink-0" />
            <div>
              <p class="text-sm font-medium">Status</p>
              <p class="text-sm text-base-content/70">
                <%= cond do %>
                  <% !@selected_event.is_verified -> %>
                    Pending approval
                  <% !@selected_event.is_deposit_paid -> %>
                    Awaiting payment
                  <% true -> %>
                    Confirmed
                <% end %>
                · {if @selected_event.is_public, do: "Public", else: "Private"}
              </p>
            </div>
          </div>

          <div
            :if={@selected_event.registrant_email || @selected_event.registrant_phone_number}
            class="flex items-start gap-2"
          >
            <.icon name="hero-envelope" class="mt-1 size-4 shrink-0" />
            <div>
              <p class="text-sm font-medium">Contact</p>
              <p class="text-sm text-base-content/70">
                {Enum.join(
                  Enum.reject(
                    [@selected_event.registrant_email, @selected_event.registrant_phone_number],
                    &is_nil/1
                  ),
                  " · "
                )}
              </p>
            </div>
          </div>

          <div class="modal-action">
            <.link patch={Path.calendar(@origin_path, action: {:edit, @selected_event.id})}>
              <.button
                type="button"
                class="btn"
              >
                Edit
              </.button>
            </.link>
            <.button
              type="button"
              class="btn btn-error"
              data-confirm={"Delete \"#{@selected_event.occasion}\"? This can't be undone."}
              phx-click="delete_event"
              phx-value-event-id={@selected_event.id}
            >
              Delete
            </.button>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  @impl true
  def update(assigns, socket) do
    {:ok, assign(socket, assigns)}
  end
end
