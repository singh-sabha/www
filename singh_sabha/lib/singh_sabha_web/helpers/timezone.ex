defmodule SinghSabhaWeb.Helpers.Timezone do
  def local do
    Application.get_env(:singh_sabha, :timezone, "America/Vancouver")
  end

  def to_local(utc_datetime) do
    DateTime.shift_zone!(utc_datetime, local())
  end

  def happening_now?(current_time, event_start_time, event_end_time) do
    DateTime.compare(current_time, event_start_time) in [:gt, :eq] &&
      DateTime.compare(current_time, event_end_time) == :lt
  end

  def format(utc_datetime, format_string \\ "%B %d, %Y at %I:%M %p") do
    utc_datetime
    |> to_local()
    |> Calendar.strftime(format_string)
  end

  def local_to_utc(datetime_string) when is_binary(datetime_string) do
    with {:ok, naive} <- NaiveDateTime.from_iso8601(datetime_string <> ":00"),
         {:ok, local_dt} <- DateTime.from_naive(naive, local()) do
      {:ok, DateTime.shift_zone!(local_dt, "Etc/UTC")}
    end
  end

  def utc_to_local(%DateTime{} = utc_datetime) do
    DateTime.shift_zone!(utc_datetime, local())
  end

  def utc_to_local(datetime_string) when is_binary(datetime_string) do
    with {:ok, datetime, _offset} <- DateTime.from_iso8601(datetime_string) do
      {:ok, DateTime.shift_zone!(datetime, local())}
    end
  end

  def all_day_param?(params), do: params["all_day"] in [true, "true", "on"]

  @doc """
  Converts local form values ("start"/"end") to UTC datetimes.

  All-day events submit plain dates; they are stored as local midnight on the
  first day through 23:59 on the last day.
  """
  def convert_datetime_params(params) do
    all_day? = all_day_param?(params)

    Enum.reduce(["start", "end"], params, fn field, acc ->
      Map.update(acc, field, nil, fn value ->
        value = if all_day?, do: all_day_value(value, field), else: value

        case local_to_utc(value) do
          {:ok, utc_datetime} -> utc_datetime
          {:error, _} -> value
        end
      end)
    end)
  end

  defp all_day_value(value, field) when is_binary(value) and byte_size(value) >= 10 do
    date = String.slice(value, 0, 10)
    if field == "start", do: date <> "T00:00", else: date <> "T23:59"
  end

  defp all_day_value(value, _field), do: value

  def convert_event_to_local(%{start: start, end: end_time} = event) do
    %{event | start: utc_to_local(start), end: utc_to_local(end_time)}
  end

  def schedule_next_tick(now) do
    seconds_until_next_minute = 60 - now.second

    # milliseconds until next minute
    seconds_until_next_minute * 1_000 - rem(elem(now.microsecond, 0), 1_000)
  end

  def format_time(%DateTime{} = utc_datetime) do
    datetime = to_local(utc_datetime)
    hour = datetime.hour
    minute = String.pad_leading("#{datetime.minute}", 2, "0")
    period = if hour < 12, do: "AM", else: "PM"
    display_hour = if hour == 0, do: 12, else: if(hour > 12, do: hour - 12, else: hour)
    "#{display_hour}:#{minute} #{period}"
  end

  @doc "Start time of an event, or \"All day\"."
  def time_label(%{all_day: true}), do: "All day"
  def time_label(%{start: start}), do: format_time(start)

  @doc "Time range of an event, or \"All day\"."
  def time_range(%{all_day: true}), do: "All day"

  def time_range(%{start: start, end: finish}),
    do: "#{format_time(start)} - #{format_time(finish)}"

  @doc "Full date/time range of an event; all-day events show dates only."
  def datetime_range(%{all_day: true, start: start, end: finish}) do
    start_date = format_date(start)
    end_date = format_date(finish)

    if start_date == end_date,
      do: "#{start_date} · All day",
      else: "#{start_date} - #{end_date} · All day"
  end

  def datetime_range(%{start: start, end: finish}) do
    if format_date(start) == format_date(finish) do
      "#{format_datetime(start)} - #{format_time(finish)}"
    else
      "#{format_datetime(start)} - #{format_datetime(finish)}"
    end
  end

  def format_hour(hour) do
    period = if hour < 12, do: "AM", else: "PM"
    display_hour = if hour == 0, do: 12, else: if(hour > 12, do: hour - 12, else: hour)
    "#{display_hour} #{period}"
  end

  def format_date(%DateTime{} = utc_datetime) do
    utc_datetime
    |> to_local()
    |> Calendar.strftime("%b %-d, %Y")
  end

  def format_datetime(%DateTime{} = utc_datetime) do
    utc_datetime
    |> to_local()
    |> Calendar.strftime("%b %-d, %Y %-I:%M %p")
  end
end
