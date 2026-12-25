defmodule SinghSabhaWeb.CalendarLive.Views.Agenda do
  use Phoenix.Component
  use SinghSabhaWeb, :html

  alias SinghSabhaWeb.Helpers.{
    Event,
    Timezone,
    EventType,
    User,
    Path,
    Colour
  }

  attr :current_date, :any, required: true
  attr :current_time, :any, required: true
  attr :current_scope, :map, default: nil
  attr :events, :list, required: true
  attr :origin_path, :map, required: true

  def agenda(assigns) do
    {single_day_events, multi_day_events} = Event.partition_events(assigns.events)

    events_by_day = group_events_by_day(single_day_events, multi_day_events, assigns.current_date)

    assigns =
      assigns
      |> assign(:events_by_day, events_by_day)

    ~H"""
    <div class="h-full overflow-auto border-t border-base-300">
      <div class="flex min-h-full flex-col p-4">
        <%= if length(@events_by_day) > 0 do %>
          <div class="space-y-6">
            <%= for day_group <- @events_by_day do %>
              <.day_group
                date={day_group.date}
                events={day_group.events}
                multi_day_events={day_group.multi_day_events}
                current_scope={@current_scope}
                origin_path={@origin_path}
              />
            <% end %>
          </div>
        <% else %>
          <div class="flex flex-1 flex-col items-center justify-center gap-2 text-base-content/60">
            <.icon name="hero-calendar-days" class="size-10" />
            <p class="text-sm md:text-base">Nothing on the calendar this month</p>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  attr :date, :any, required: true
  attr :events, :list, required: true
  attr :multi_day_events, :list, required: true
  attr :current_scope, :any, required: true
  attr :origin_path, :map, required: true

  defp day_group(assigns) do
    sorted_events = Enum.sort_by(assigns.events, & &1.start, DateTime)

    assigns = assign(assigns, :sorted_events, sorted_events)

    ~H"""
    <div class="space-y-4">
      <div class="sticky top-0 flex items-center gap-4 bg-base-100 py-2 z-10">
        <p class="text-sm font-semibold">
          <span class="sm:hidden">{Calendar.strftime(@date, "%a, %b %-d")}</span>
          <span class="hidden sm:inline">{Calendar.strftime(@date, "%A, %B %-d, %Y")}</span>
        </p>
      </div>

      <div class="space-y-2">
        <%= for event <- @multi_day_events do %>
          <% event_start = DateTime.to_date(event.start) %>
          <% event_end = DateTime.to_date(event.end) %>
          <% current_date = @date %>
          <% event_total_days = Date.diff(event_end, event_start) + 1 %>
          <% event_current_day = Date.diff(current_date, event_start) + 1 %>

          <.event_card
            event={event}
            event_current_day={event_current_day}
            event_total_days={event_total_days}
            current_scope={@current_scope}
            origin_path={@origin_path}
          />
        <% end %>
        <%= for event <- @sorted_events do %>
          <.event_card
            event={event}
            current_scope={@current_scope}
            origin_path={@origin_path}
          />
        <% end %>
      </div>
    </div>
    """
  end

  attr :event, :map, required: true
  attr :event_current_day, :integer, default: nil
  attr :event_total_days, :integer, default: nil
  attr :current_scope, :any, required: true
  attr :origin_path, :map, required: true

  defp event_card(assigns) do
    assigns =
      assigns
      |> assign(:colour, EventType.event_type_to_colour(assigns.event.event_type.display_name))
      |> assign(:status, EventType.status(assigns.event))
      |> assign(:privileged, User.privileged?(assigns.current_scope))

    ~H"""
    <.link
      patch={Path.calendar(@origin_path, action: {:show, @event.id})}
      class={[
        "flex items-center gap-4 rounded-md border px-4 py-3 text-sm",
        Colour.event_colour(),
        @privileged && EventType.status_class(@event)
      ]}
    >
      <div class="w-16 shrink-0 text-xs tabular-nums sm:w-20">
        <%= if @event.all_day or (@event_total_days || 1) > 1 do %>
          <p class="font-medium">All day</p>
        <% else %>
          <p class="font-medium">{Timezone.format_time(@event.start)}</p>
          <p class="text-base-content/60">{Timezone.format_time(@event.end)}</p>
        <% end %>
      </div>

      <div class="min-w-0 flex-1 space-y-0.5">
        <p class="flex items-center gap-2 font-medium">
          <span class={["size-2 shrink-0 rounded-full", Colour.dot_colour(@colour)]}></span>
          <span class="truncate">{@event.occasion}</span>
        </p>
        <p class="flex min-w-0 items-center gap-1.5 text-xs text-base-content/60">
          <span :if={(@event_total_days || 1) > 1} class="shrink-0">
            Day {@event_current_day} of {@event_total_days} ·
          </span>
          <span class="shrink-0">{@event.event_type.display_name} ·</span>
          <.event_host event={@event} scope={@current_scope} />
        </p>
      </div>

      <span
        :if={@privileged}
        class={["badge badge-sm hidden shrink-0 gap-1.5 sm:inline-flex", Colour.neutral_colour()]}
      >
        <span class={["size-1.5 rounded-full", Colour.dot_colour(elem(@status, 1))]}></span>
        {elem(@status, 0)}
      </span>
    </.link>
    """
  end

  defp group_events_by_day(single_day_events, multi_day_events, current_date) do
    all_dates = %{}

    all_dates =
      Enum.reduce(single_day_events, all_dates, fn event, acc ->
        event_date = DateTime.to_date(event.start)

        if event_date.year == current_date.year && event_date.month == current_date.month do
          Map.update(
            acc,
            event_date,
            %{date: event_date, events: [event], multi_day_events: []},
            fn existing ->
              %{existing | events: [event | existing.events]}
            end
          )
        else
          acc
        end
      end)

    all_dates =
      Enum.reduce(multi_day_events, all_dates, fn event, acc ->
        event_start = DateTime.to_date(event.start)
        event_end = DateTime.to_date(event.end)

        event_start
        |> Date.range(event_end)
        |> Enum.reduce(acc, fn date, inner_acc ->
          if date.year == current_date.year && date.month == current_date.month do
            Map.update(
              inner_acc,
              date,
              %{date: date, events: [], multi_day_events: [event]},
              fn existing ->
                %{existing | multi_day_events: [event | existing.multi_day_events]}
              end
            )
          else
            inner_acc
          end
        end)
      end)

    all_dates
    |> Map.values()
    |> Enum.sort_by(& &1.date, Date)
  end
end
