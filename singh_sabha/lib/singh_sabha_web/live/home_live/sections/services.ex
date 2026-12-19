defmodule SinghSabhaWeb.HomeLive.Sections.Services do
  use Phoenix.Component
  use SinghSabhaWeb, :html

  alias SinghSabhaWeb.Helpers.{EventType, Colour}

  attr :event_types, :list, required: true
  attr :current_scope, :map, default: nil

  def section(assigns) do
    ~H"""
    <section class="space-y-8" id="services">
      <.section_header
        title="Our Services"
        description="Explore or book any of the various services we offer."
      />

      <div class="grid grid-cols-1 gap-4 md:grid-cols-2 lg:grid-cols-3">
        <%= for event_type <- @event_types do %>
          <.event_type_card event_type={event_type} />
        <% end %>
      </div>
    </section>
    """
  end

  attr :event_type, :map, required: true
  attr :current_scope, :map, default: nil

  defp event_type_card(assigns) do
    colour = EventType.event_type_to_colour(assigns.event_type.display_name)

    assigns = assign(assigns, :colour, colour)

    ~H"""
    <.link
      id={"service-#{@event_type.id}"}
      navigate={~p"/calendar/new?#{[type: @event_type.id]}"}
      class={[
        "flex flex-col gap-3 rounded-md border border-base-300 bg-base-100 p-5 transition-colors hover:border-base-content/25"
      ]}
    >
      <h4 class="flex items-center gap-2 font-semibold leading-tight">
        <span class={["size-2 shrink-0 rounded-full", Colour.dot_colour(@colour)]}></span>
        {@event_type.display_name}
      </h4>

      <p class="text-sm opacity-80 leading-relaxed">
        {@event_type.description}
      </p>

      <span class="mt-auto inline-flex items-center gap-1 pt-1 text-xs font-medium text-base-content/60">
        Book this service <.icon name="hero-arrow-right" class="size-3" />
      </span>
    </.link>
    """
  end
end
