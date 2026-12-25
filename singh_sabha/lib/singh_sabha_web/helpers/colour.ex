defmodule SinghSabhaWeb.Helpers.Colour do
  @neutral "border-base-300 bg-base-100 text-base-content"

  # Shared neutral surface for badges, pills and alerts.
  def neutral_colour, do: @neutral

  # Alerts are a neutral card; the kind shows only in the icon's colour.
  def alert_colour(_kind), do: @neutral

  def icon_colour(:green), do: "text-green-600 dark:text-green-500"
  def icon_colour(:blue), do: "text-blue-600 dark:text-blue-500"
  def icon_colour(:red), do: "text-red-600 dark:text-red-500"
  def icon_colour(:yellow), do: "text-yellow-600 dark:text-yellow-500"
  def icon_colour(_kind), do: "text-base-content/60"

  def dot_colour(:gray), do: "bg-neutral-400 dark:bg-neutral-500"
  def dot_colour(:green), do: "bg-green-600 dark:bg-green-500"
  def dot_colour(:blue), do: "bg-blue-600 dark:bg-blue-500"
  def dot_colour(:red), do: "bg-red-600 dark:bg-red-500"
  def dot_colour(:orange), do: "bg-orange-600 dark:bg-orange-500"
  def dot_colour(:purple), do: "bg-purple-600 dark:bg-purple-500"
  def dot_colour(:yellow), do: "bg-yellow-600 dark:bg-yellow-500"

  # "Dot" event style: neutral surface one step off the page colour in both
  # themes so events stand out, with the event type conveyed by a dot.
  def event_colour,
    do:
      "border-base-300 bg-base-200 text-base-content transition-colors hover:border-base-content/25 hover:bg-base-300/60"
end
