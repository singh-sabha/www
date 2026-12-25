defmodule SinghSabhaWeb.Helpers.Event do
  alias SinghSabhaWeb.Helpers.User

  @doc """
  Who an event is for: the family's name when the viewer may see it,
  `:gurdwara` for its own programmes, or `:private` when the name is hidden.
  """
  def host(%{registrant_full_name: name} = event, scope) when is_binary(name) and name != "" do
    owner? = scope && SinghSabha.Events.owned_by?(event, scope.user)
    if User.privileged?(scope) or event.is_public or owner?, do: name, else: :private
  end

  def host(_event, _scope), do: :gurdwara

  def find_event(event_id, events) do
    Enum.find(events, &(&1.id == event_id))
  end

  def partition_events(events) do
    Enum.split_with(events, fn event ->
      start_date = DateTime.to_date(event.start)
      end_date = DateTime.to_date(event.end)
      # All-day events never sit on the hourly grid; they render as banners.
      not event.all_day and Date.compare(start_date, end_date) == :eq
    end)
  end

  def get_month_label(date, :abbreviation), do: Calendar.strftime(date, "%b")
  def get_month_label(date, :full), do: Calendar.strftime(date, "%B")

  def get_total_events(events, date, :agenda) do
    Enum.count(events, fn event ->
      event_start = DateTime.to_date(event.start)
      event_start.year == date.year && event_start.month == date.month
    end)
  end

  def get_total_events(events, date, :year) do
    Enum.count(events, fn event ->
      DateTime.to_date(event.start).year <= date.year and
        DateTime.to_date(event.end).year >= date.year
    end)
  end

  def get_total_events(events, date, :day) do
    Enum.count(events, fn event ->
      start_date = DateTime.to_date(event.start)
      end_date = DateTime.to_date(event.end)

      Date.compare(date, start_date) != :lt and
        Date.compare(date, end_date) != :gt
    end)
  end

  def get_total_events(events, date, :week) do
    week_start = Date.beginning_of_week(date, :sunday)
    week_end = Date.end_of_week(date, :sunday)

    Enum.count(events, fn event ->
      start_date = DateTime.to_date(event.start)
      end_date = DateTime.to_date(event.end)

      Date.compare(start_date, week_end) != :gt and
        Date.compare(end_date, week_start) != :lt
    end)
  end

  def get_total_events(events, date, :month) do
    month_start = Date.beginning_of_month(date)
    month_end = Date.end_of_month(date)

    Enum.count(events, fn event ->
      start_date = DateTime.to_date(event.start)
      end_date = DateTime.to_date(event.end)

      Date.compare(start_date, month_end) != :gt and
        Date.compare(end_date, month_start) != :lt
    end)
  end

  @doc """
  Hour the week/day views should scroll to on load: just before the first event,
  or the start of working hours when there are none.
  """
  def initial_scroll_hour(events, working_hours) do
    case events |> Enum.map(& &1.start.hour) |> Enum.min(fn -> nil end) do
      nil -> trunc(working_hours.start)
      hour -> max(hour - 1, 0)
    end
  end

  def get_visible_hours(:working_hours, working_hours),
    do: Enum.to_list(trunc(working_hours.start)..ceil(working_hours.end))

  def get_visible_hours(:all_hours, _working_hours), do: Enum.to_list(0..23)

  def get_overlap_info(grouped_events) do
    for {group, group_index} <- Enum.with_index(grouped_events),
        event <- group do
      overlapping_group_indices =
        grouped_events
        |> Enum.with_index()
        |> Enum.filter(fn {other_group, other_index} ->
          other_index == group_index or
            Enum.any?(other_group, fn other_event ->
              events_overlap?(event, other_event)
            end)
        end)
        |> Enum.map(fn {_group, index} -> index end)

      {event, group_index, overlapping_group_indices}
    end
  end

  def group_overlapping_events(events) do
    sorted = Enum.sort_by(events, & &1.start, DateTime)

    Enum.reduce(sorted, [], fn event, groups ->
      event_start = event.start

      group_index =
        Enum.find_index(groups, fn group ->
          last_event = List.last(group)
          last_event_end = last_event.end
          DateTime.compare(event_start, last_event_end) != :lt
        end)

      case group_index do
        nil ->
          groups ++ [[event]]

        index ->
          List.update_at(groups, index, fn group -> group ++ [event] end)
      end
    end)
  end

  def events_overlap?(event1, event2) do
    DateTime.compare(event1.start, event2.end) == :lt and
      DateTime.compare(event1.end, event2.start) == :gt
  end

  @doc """
  Which part of the hour cell starting at `hour` falls outside working hours.

  Working hours may start/end on a half hour (e.g. `start: 4.5`), so a cell can
  be partly shaded. Returns `:all`, `:none`, `{:top, fraction}` or
  `{:bottom, fraction}`.
  """
  # The Gurdwara keeps the same hours every day of the week.
  def disabled_portion(_day, hour, working_hours) do
    %{start: work_start, end: work_end} = working_hours

    cond do
      hour + 1 <= work_start or hour >= work_end -> :all
      hour < work_start -> {:top, work_start - hour}
      hour + 1 > work_end -> {:bottom, hour + 1 - work_end}
      true -> :none
    end
  end

  @doc "Inline style for the shaded overlay of a partly-working hour cell."
  def disabled_style({:top, fraction}), do: "top: 0; height: #{fraction * 100}%"
  def disabled_style({:bottom, fraction}), do: "bottom: 0; height: #{fraction * 100}%"

  def get_event_style(event, relative_position, total_overlapping, hours) do
    first_hour = List.first(hours)
    last_hour = List.last(hours)

    start_minutes = event.start.hour * 60 + event.start.minute
    end_minutes = event.end.hour * 60 + event.end.minute

    visible_start_minutes = first_hour * 60
    visible_end_minutes = (last_hour + 1) * 60
    visible_range = visible_end_minutes - visible_start_minutes

    top = (start_minutes - visible_start_minutes) / visible_range * 100
    height = (end_minutes - start_minutes) / visible_range * 100

    width = 100 / total_overlapping
    left = relative_position * width

    "top: #{top}%; height: #{height}%; width: #{width}%; left: #{left}%;"
  end
end
