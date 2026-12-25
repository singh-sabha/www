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
        title="Coming up"
        description="Services and programmes at the Gurdwara. Everyone is welcome."
      />

      <div class="overflow-hidden rounded-lg border border-base-300 bg-base-100">
        <ul :if={@upcoming != []} id="upcoming-list" class="divide-y divide-base-300">
          <li :for={event <- @upcoming}>
            <.event_row event={event} current_time={@current_time} />
          </li>
        </ul>
        <p :if={@upcoming == []} class="px-6 py-10 text-center text-sm text-base-content/60">
          Nothing on the calendar for the next month.
        </p>
        <.link
          navigate={~p"/calendar"}
          class="flex items-center justify-center gap-1 border-t border-base-300 px-4 py-3 text-sm font-medium transition-colors hover:bg-base-200"
        >
          See the full calendar <.icon name="hero-arrow-right" class="size-4" />
        </.link>
      </div>
    </section>
    """
  end

  attr :event, :map, required: true
  attr :current_time, :any, required: true

  defp event_row(assigns) do
    assigns =
      assigns
      |> assign(:colour, EventType.event_type_to_colour(assigns.event.event_type.display_name))
      |> assign(:time_label, time_label(assigns.event, assigns.current_time))

    ~H"""
    <.link
      navigate={~p"/calendar/#{@event.id}"}
      class="group flex items-center gap-4 px-4 py-3 transition-colors hover:bg-base-200 sm:px-6"
    >
      <.date_tile date={DateTime.to_date(@event.start)} />
      <div class="min-w-0 flex-1 space-y-0.5">
        <p class="truncate font-medium">{@event.occasion}</p>
        <p class="flex items-center gap-2 truncate text-sm text-base-content/60">
          <span class={["size-2 shrink-0 rounded-full", Colour.dot_colour(@colour)]}></span>
          <span class="truncate">
            {@event.event_type.display_name} · {Timezone.time_range(@event)}
          </span>
        </p>
      </div>
      <.time_badge :if={@time_label} label={@time_label} />
      <.icon
        name="hero-chevron-right"
        class="hidden size-4 shrink-0 text-base-content/40 transition-transform group-hover:translate-x-0.5 sm:block"
      />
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
      # Further out, the date tile already says when.
      true -> nil
    end
  end
end
