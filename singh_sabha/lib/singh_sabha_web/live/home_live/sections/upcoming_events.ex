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

      <%= if @upcoming != [] do %>
        <% [next | rest] = @upcoming %>
        <div class={[
          "mx-auto grid gap-4",
          if(rest == [], do: "max-w-xl", else: "max-w-5xl lg:grid-cols-5")
        ]}>
          <.featured_card
            event={next}
            current_time={@current_time}
            class={rest != [] && "lg:col-span-3"}
          />

          <div :if={rest != []} class="flex flex-col gap-3 lg:col-span-2">
            <p class="text-xs font-semibold uppercase tracking-wide text-base-content/50">
              Later this week
            </p>
            <.compact_card
              :for={event <- Enum.take(rest, 4)}
              event={event}
              current_time={@current_time}
            />
            <.link
              :if={length(rest) > 4}
              navigate={~p"/calendar?view=agenda"}
              class="text-sm font-medium text-base-content/70 hover:text-base-content"
            >
              View all {length(@upcoming)} events <.icon name="hero-arrow-right" class="size-3" />
            </.link>
          </div>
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
  attr :class, :any, default: nil

  defp featured_card(assigns) do
    assigns =
      assigns
      |> assign(:colour, EventType.event_type_to_colour(assigns.event.event_type.display_name))
      |> assign(:time_label, time_label(assigns.event, assigns.current_time))

    ~H"""
    <.link
      navigate={~p"/calendar/#{@event.id}"}
      class={[
        "group flex flex-col gap-4 rounded-md border border-base-300 bg-base-100 p-6 transition-colors hover:border-base-content/25",
        @class
      ]}
    >
      <div class="flex items-center justify-between gap-2">
        <p class="text-xs font-semibold uppercase tracking-wide text-base-content/50">Next up</p>
        <.time_badge label={@time_label} />
      </div>

      <div class="space-y-2">
        <p class="flex items-center gap-2 text-xs font-medium text-base-content/60">
          <span class={["size-2 rounded-full", Colour.dot_colour(@colour)]}></span>
          {@event.event_type.display_name}
        </p>
        <h3 class="text-2xl font-semibold leading-tight tracking-tight">{@event.occasion}</h3>
      </div>

      <div class="space-y-2 text-sm text-base-content/70">
        <p class="flex items-center gap-2">
          <.icon name="hero-clock" class="size-4 shrink-0" />
          {Timezone.datetime_range(@event)}
        </p>
        <p class="flex items-center gap-2">
          <.icon name="hero-user" class="size-4 shrink-0" />
          {@event.registrant_full_name || "Gurdwara Singh Sabha"}
        </p>
      </div>

      <span class="mt-auto inline-flex items-center gap-1 text-sm font-medium">
        View details
        <.icon
          name="hero-arrow-right"
          class="size-4 transition-transform group-hover:translate-x-0.5"
        />
      </span>
    </.link>
    """
  end

  attr :event, :map, required: true
  attr :current_time, :any, required: true

  defp compact_card(assigns) do
    assigns =
      assigns
      |> assign(:colour, EventType.event_type_to_colour(assigns.event.event_type.display_name))
      |> assign(:time_label, time_label(assigns.event, assigns.current_time))

    ~H"""
    <.link
      navigate={~p"/calendar/#{@event.id}"}
      class="flex items-center gap-3 rounded-md border border-base-300 bg-base-100 p-3 transition-colors hover:border-base-content/25"
    >
      <span class={["size-2 shrink-0 rounded-full", Colour.dot_colour(@colour)]}></span>
      <div class="min-w-0 flex-1">
        <p class="truncate text-sm font-medium">{@event.occasion}</p>
        <p class="truncate text-xs text-base-content/60">{Timezone.datetime_range(@event)}</p>
      </div>
      <.time_badge label={@time_label} />
    </.link>
    """
  end

  attr :label, :string, required: true

  defp time_badge(assigns) do
    ~H"""
    <span class={["badge badge-sm shrink-0 gap-1.5", Colour.neutral_colour()]}>
      <%= if @label == "Happening now" do %>
        <span class="relative flex size-2 shrink-0">
          <span class={[
            "absolute inline-flex h-full w-full animate-ping rounded-full opacity-75",
            Colour.dot_colour(:red)
          ]}>
          </span>
          <span class={["relative inline-flex size-2 rounded-full", Colour.dot_colour(:red)]}></span>
        </span>
      <% else %>
        <.icon name="hero-clock" class="size-3 shrink-0" />
      <% end %>
      {@label}
    </span>
    """
  end

  defp time_label(event, current_time) do
    days_until = Date.diff(DateTime.to_date(event.start), current_time)

    cond do
      Timezone.happening_now?(current_time, event.start, event.end) -> "Happening now"
      days_until == 0 -> "Today"
      days_until == 1 -> "Tomorrow"
      days_until <= 7 -> "In #{days_until} days"
      true -> Calendar.strftime(event.start, "%b %-d")
    end
  end
end
