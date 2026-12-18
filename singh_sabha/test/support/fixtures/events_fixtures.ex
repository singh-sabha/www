defmodule SinghSabha.EventsFixtures do
  @moduledoc """
  This module defines test helpers for creating
  entities via the `SinghSabha.Events` context.
  """

  alias SinghSabha.Events

  @doc """
  Generate an event type.
  """
  def event_type_fixture(attrs \\ %{}) do
    {:ok, event_type} =
      attrs
      |> Enum.into(%{
        display_name: "Akhand Path #{System.unique_integer([:positive])}",
        description: "A test event type"
      })
      |> Events.create_event_type()

    event_type
  end

  @doc """
  Generate an event (a timed, one-hour event unless overridden).
  """
  def event_fixture(attrs \\ %{}) do
    attrs = Enum.into(attrs, %{})
    type = Map.get_lazy(attrs, :type, fn -> event_type_fixture().id end)

    {:ok, event} =
      %{
        type: type,
        occasion: "Some occasion",
        start: ~U[2027-03-01 17:00:00Z],
        end: ~U[2027-03-01 18:00:00Z]
      }
      |> Map.merge(attrs)
      |> Map.put(:type, type)
      |> Events.create_event()

    event
  end
end
