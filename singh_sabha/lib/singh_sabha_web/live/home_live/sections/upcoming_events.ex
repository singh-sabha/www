defmodule SinghSabhaWeb.HomeLive.Sections.UpcomingEvents do
  use Phoenix.Component
  use SinghSabhaWeb, :html

  alias SinghSabhaWeb.Helpers.{Timezone, EventType, Colour}

  attr :upcoming, :list, required: true
  attr :current_time, :any, required: true

  def section(assigns) do
    ~H"""
    <section class="space-y-8" id="upcoming-events">
      <.section_header
        title="Upcoming This Week"
        description="Join us for this week's upcoming events."
      >
        <:badge :if={length(@upcoming) > 0}>
          <span class={["badge badge-sm", Colour.neutral_colour()]}>
            {length(@upcoming)} {if length(@upcoming) == 1, do: "event", else: "events"}
          </span>
        </:badge>
      </.section_header>

      <%= if length(@upcoming) > 0 do %>
        <div
          class="carousel w-full rounded-box snap-x snap-mandatory overflow-x-hidden"
          phx-hook="AutoCarousel"
          id="auto-carousel"
        >
          <%= for {event, index} <- Enum.with_index(@upcoming) do %>
            <div
              id={"event-#{index}"}
              class="carousel-item w-full flex-shrink-0 snap-center justify-center"
            >
              <.event_card event={event} current_time={@current_time} />
            </div>
          <% end %>
        </div>
      <% else %>
        <div class="flex flex-col items-center justify-center gap-2 rounded-box">
          <.icon name="hero-calendar-days" class="size-10 text-base-content/70" />
          <p class="text-sm text-base-content/60">No upcoming events this week</p>
        </div>
      <% end %>
    </section>
    """
  end

  attr :event, :map, required: true
  attr :current_time, :any, required: true

  defp event_card(assigns) do
    colour = EventType.event_type_to_colour(assigns.event.event_type.display_name)

    event_start_date = DateTime.to_date(assigns.event.start)

    days_until = Date.diff(event_start_date, assigns.current_time)

    time_label =
      cond do
        Timezone.happening_now?(assigns.current_time, assigns.event.start, assigns.event.end) ->
          "Happening Now"

        days_until == 0 ->
          "Today"

        days_until == 1 ->
          "Tomorrow"

        days_until <= 7 ->
          "In #{days_until} days"

        true ->
          Calendar.strftime(assigns.event.start, "%b %-d")
      end

    assigns =
      assigns
      |> assign(:colour, colour)
      |> assign(:time_label, time_label)

    ~H"""
    <div class={[
      "w-full max-w-md flex flex-col gap-3 rounded-md border p-4",
      Colour.event_colour()
    ]}>
      <div class={["badge badge-sm gap-1.5 w-fit", Colour.neutral_colour()]}>
        <%= if @time_label == "Happening Now" do %>
          <span class="relative flex size-2 shrink-0">
            <span class={[
              "absolute inline-flex h-full w-full animate-ping rounded-full opacity-75",
              Colour.dot_colour(:red)
            ]}>
            </span>
            <span class={["relative inline-flex size-2 rounded-full", Colour.dot_colour(:red)]}>
            </span>
          </span>
        <% else %>
          <.icon name="hero-clock" class="size-3 shrink-0" />
        <% end %>
        {@time_label}
      </div>

      <h4 class="flex items-start gap-2 font-semibold leading-tight">
        <span class={["mt-1.5 size-2 shrink-0 rounded-full", Colour.dot_colour(@colour)]}></span>
        <span class="line-clamp-2">{@event.occasion}</span>
      </h4>

      <div class="flex items-center gap-1.5">
        <.icon name="hero-user" class="size-3 shrink-0 text-base-content/70" />
        <p class="text-xs">
          <%= if @event.registrant_full_name do %>
            {@event.registrant_full_name}
          <% else %>
            <span class="flex items-center gap-1">
              <.icon name="hero-check-badge" class="size-3 bg-info" /> Gurdwara Singh Sabha
            </span>
          <% end %>
        </p>
      </div>

      <div class="flex items-center gap-1.5">
        <.icon name="hero-tag" class="size-3 shrink-0 text-base-content/70" />
        <p class="text-xs">{@event.event_type.display_name}</p>
      </div>

      <div class="flex items-center gap-1.5">
        <.icon name="hero-calendar" class="size-3 shrink-0 text-base-content/70" />
        <p class="text-xs">
          {Timezone.datetime_range(@event)}
        </p>
      </div>
    </div>
    """
  end
end
