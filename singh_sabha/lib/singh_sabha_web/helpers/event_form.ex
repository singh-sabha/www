defmodule SinghSabhaWeb.Helpers.EventForm do
  @moduledoc """
  Helpers for the start/end inputs shared by the event forms, which switch
  between `datetime-local` and `date` inputs when "All day" is toggled.
  """

  alias SinghSabhaWeb.Helpers.Timezone

  @doc """
  Params suitable for validating with a changeset: all-day dates are expanded
  to full datetimes so they cast cleanly.
  """
  def cast_params(params) do
    if Timezone.all_day_param?(params) do
      params
      |> Map.update("start", nil, &expand(&1, "T00:00:00"))
      |> Map.update("end", nil, &expand(&1, "T23:59:00"))
    else
      # switching back from "All day" leaves bare dates behind
      params
      |> Map.update("start", nil, &default_time(&1, "T09:00:00"))
      |> Map.update("end", nil, &default_time(&1, "T10:00:00"))
    end
  end

  defp default_time(value, time) when is_binary(value) and byte_size(value) == 10,
    do: value <> time

  defp default_time(value, _time), do: value

  defp expand(value, time) when is_binary(value) and byte_size(value) >= 10,
    do: String.slice(value, 0, 10) <> time

  defp expand(value, _time), do: value

  @doc """
  Value to show in a start/end input for the current mode, given whatever the
  form currently holds (a `DateTime`, a params string, or nil).
  """
  def input_value(nil, _all_day?, _default_time), do: nil
  def input_value("", _all_day?, _default_time), do: nil

  def input_value(%DateTime{} = value, all_day?, _default_time) do
    if all_day?,
      do: value |> DateTime.to_date() |> Date.to_iso8601(),
      else: Calendar.strftime(value, "%Y-%m-%dT%H:%M")
  end

  def input_value(value, true, _default_time) when is_binary(value),
    do: String.slice(value, 0, 10)

  def input_value(value, false, default_time) when is_binary(value) do
    # switching back from "All day" leaves a bare date behind
    if byte_size(value) == 10, do: value <> "T" <> default_time, else: String.slice(value, 0, 16)
  end

  def input_value(value, _all_day?, _default_time), do: value
end
