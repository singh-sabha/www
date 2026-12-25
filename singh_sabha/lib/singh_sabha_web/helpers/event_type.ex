defmodule SinghSabhaWeb.Helpers.EventType do
  def event_type_to_colour("Other"), do: :gray
  def event_type_to_colour("Funeral"), do: :green
  def event_type_to_colour("Sukhmani Sahib Path"), do: :blue
  def event_type_to_colour("Sehaj Path"), do: :red
  def event_type_to_colour("Akhand Path"), do: :orange
  def event_type_to_colour("Langar"), do: :purple
  def event_type_to_colour("Anand Karaj"), do: :yellow
  # Types added later (or in tests) fall back to the neutral dot.
  def event_type_to_colour(_name), do: :gray

  @doc "A booking's status, as a label and dot colour."
  def status(%{is_verified: false}), do: {"Pending approval", :red}
  def status(%{is_deposit_paid: false}), do: {"Awaiting payment", :yellow}
  def status(_event), do: {"Confirmed", :green}

  @doc """
  Staff-only treatment for calendar blocks: unconfirmed bookings get a dashed
  outline, and ones still waiting on approval are also faded.
  """
  def status_class(%{is_verified: false}), do: "border-dashed opacity-60"
  def status_class(%{is_deposit_paid: false}), do: "border-dashed"
  def status_class(_event), do: nil
end
