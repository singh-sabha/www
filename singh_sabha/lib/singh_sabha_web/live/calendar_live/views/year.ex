defmodule SinghSabhaWeb.CalendarLive.Views.Year do
  @moduledoc "Twelve small months, with a dot for each event type on a day."
  use Phoenix.Component
  use SinghSabhaWeb, :html

  alias SinghSabhaWeb.Helpers.{EventType, Path, Colour}

  @max_dots 3

  attr :current_date, :any, required: true
  attr :current_time, :any, required: true
  attr :events, :list, required: true
  attr :origin_path, :map, required: true

  def year(assigns) do
    year = assigns.current_date.year

    assigns =
      assigns
      |> assign(:year, year)
      |> assign(:today, DateTime.to_date(assigns.current_time))
      |> assign(:by_day, events_by_day(assigns.events, year))

    ~H"""
    <div class="flex flex-col items-center justify-center gap-2 border-t border-base-300 py-24 text-base-content/60 sm:hidden">
      <.icon name="hero-device-phone-mobile" class="size-10" />
      <p class="text-sm">The year view needs a wider screen.</p>
      <.link
        patch={Path.calendar(%{@origin_path | view: :month})}
        class="btn btn-sm mt-2"
      >
        Open the month view
      </.link>
    </div>

    <div class="hidden h-full overflow-auto border-t border-base-300 p-4 sm:block">
      <div id="year-view" class="grid gap-4 sm:grid-cols-2 lg:grid-cols-3 2xl:grid-cols-4">
        <.month_card
          :for={month <- 1..12}
          first={Date.new!(@year, month, 1)}
          today={@today}
          by_day={@by_day}
          origin_path={@origin_path}
        />
      </div>
    </div>
    """
  end

  attr :first, Date, required: true
  attr :today, Date, required: true
  attr :by_day, :map, required: true
  attr :origin_path, :map, required: true

  defp month_card(assigns) do
    assigns =
      assigns
      |> assign(:blanks, Date.day_of_week(assigns.first, :sunday) - 1)
      |> assign(:days, Date.range(assigns.first, Date.end_of_month(assigns.first)))

    ~H"""
    <section class="rounded-lg border border-base-300">
      <.link
        patch={Path.calendar(%{@origin_path | view: :month, date: @first})}
        class="block border-b border-base-300 py-2 text-center text-sm font-semibold transition-colors hover:bg-base-200"
      >
        {Calendar.strftime(@first, "%B")}
      </.link>
      <div class="grid grid-cols-7 gap-y-1 p-2 text-center">
        <span
          :for={day <- ~w(Sun Mon Tue Wed Thu Fri Sat)}
          class="pb-1 text-[11px] font-medium text-base-content/50"
        >
          {day}
        </span>
        <span :for={_ <- List.duplicate(nil, @blanks)}></span>
        <.day_cell
          :for={date <- @days}
          date={date}
          today?={date == @today}
          events={Map.get(@by_day, date, [])}
          origin_path={@origin_path}
        />
      </div>
    </section>
    """
  end

  attr :date, Date, required: true
  attr :today?, :boolean, required: true
  attr :events, :list, required: true
  attr :origin_path, :map, required: true

  defp day_cell(assigns) do
    colours =
      assigns.events
      |> Enum.map(&EventType.event_type_to_colour(&1.event_type.display_name))
      |> Enum.uniq()

    assigns =
      assigns
      |> assign(:colours, Enum.take(colours, @max_dots))
      |> assign(:extra, max(length(assigns.events) - @max_dots, 0))

    ~H"""
    <.link
      patch={Path.calendar(%{@origin_path | view: :day, date: @date})}
      class="flex flex-col items-center gap-0.5 rounded-md py-1 transition-colors hover:bg-base-200"
      aria-label={
        "#{Calendar.strftime(@date, "%B %-d")}, #{length(@events)} #{if length(@events) == 1, do: "event", else: "events"}"
      }
    >
      <span class={[
        "flex size-6 items-center justify-center rounded-full text-xs tabular-nums",
        @today? && "bg-primary font-semibold text-primary-content"
      ]}>
        {@date.day}
      </span>
      <span class="flex h-1.5 items-center gap-0.5">
        <span :for={colour <- @colours} class={["size-1.5 rounded-full", Colour.dot_colour(colour)]}>
        </span>
        <span :if={@extra > 0} class="text-[9px] leading-none text-base-content/60">
          +{@extra}
        </span>
      </span>
    </.link>
    """
  end

  # Each event on every day it covers, within the year.
  defp events_by_day(events, year) do
    year_start = Date.new!(year, 1, 1)
    year_end = Date.new!(year, 12, 31)

    Enum.reduce(events, %{}, fn event, acc ->
      first = Enum.max([DateTime.to_date(event.start), year_start], Date)
      last = Enum.min([DateTime.to_date(event.end), year_end], Date)

      if Date.compare(first, last) == :gt do
        acc
      else
        Enum.reduce(Date.range(first, last), acc, fn date, acc ->
          Map.update(acc, date, [event], &(&1 ++ [event]))
        end)
      end
    end)
  end
end
