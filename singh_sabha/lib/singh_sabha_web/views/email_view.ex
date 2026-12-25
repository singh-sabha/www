defmodule SinghSabhaWeb.EmailView do
  use Phoenix.View,
    root: "lib/singh_sabha_web/templates",
    namespace: SinghSabhaWeb

  alias SinghSabhaWeb.Helpers.Timezone

  use Phoenix.Component

  # Building blocks shared by every email template. The layout styles them.

  attr :tone, :atom, default: :neutral, values: [:green, :yellow, :red, :blue, :neutral]
  slot :inner_block, required: true

  @doc "A short status line with a coloured dot above the heading."
  def status(assigns) do
    ~H"""
    <p class="status"><span class={"dot dot-#{@tone}"}></span>{render_slot(@inner_block)}</p>
    """
  end

  slot :row do
    attr :label, :string, required: true
  end

  @doc "Label and value rows, like the event details on the site."
  def details(assigns) do
    ~H"""
    <table class="details" role="presentation" cellpadding="0" cellspacing="0">
      <tr :for={row <- @row}>
        <td class="k">{row.label}</td>
        <td class="v">{render_slot(row)}</td>
      </tr>
    </table>
    """
  end

  @doc "The standard rows for an event: what, type, when and time."
  attr :event, :map, required: true
  attr :requested, :boolean, default: false, doc: "show the requested day, not the confirmed time"
  slot :inner_block

  def event_details(assigns) do
    ~H"""
    <.details>
      <:row label="Event">{@event.occasion}</:row>
      <:row :if={Ecto.assoc_loaded?(@event.event_type)} label="Type">
        {@event.event_type.display_name}
      </:row>
      <:row :if={@requested} label="Requested">{format_date(@event.requested)}</:row>
      <:row :if={!@requested} label="Date">{format_date_range(@event.start, @event.end)}</:row>
      <:row :if={!@requested} label="Time">{format_event_time(@event)}</:row>
    </.details>
    """
  end

  attr :title, :string, required: true
  attr :body, :string, required: true

  @doc "A shaded block for a message from a person, like what to fix or why."
  def note(assigns) do
    ~H"""
    <div class="note">
      <p class="note-title">{@title}</p>
      <p class="note-body">{@body}</p>
    </div>
    """
  end

  attr :href, :string, required: true
  slot :inner_block, required: true

  def button(assigns) do
    ~H"""
    <a href={@href} class="button">{render_slot(@inner_block)}</a>
    """
  end

  @doc false
  # Footer line for guest emails: point questions at the booking's reference.
  def reference_text(%{id: id}) when is_binary(id), do: " and include reference #{id}"
  def reference_text(_), do: ""

  @doc "Link to the guest's booking status page, or nil for events without one."
  def status_url(%{status_token: token}) when is_binary(token),
    do: SinghSabhaWeb.Endpoint.url() <> "/bookings/" <> token

  def status_url(_event), do: nil

  # Staff links: each email sent to admins and mods opens the thing to act on.
  @doc "The request's review screen in Notifications."
  def review_url(event), do: SinghSabhaWeb.Endpoint.url() <> "/users/notifications/" <> event.id

  @doc "The staff page for an Anand Karaj booking form."
  def staff_form_url(event), do: SinghSabhaWeb.Endpoint.url() <> "/users/anand-karaj/" <> event.id

  @doc "The event on the calendar."
  def event_url(event), do: SinghSabhaWeb.Endpoint.url() <> "/calendar/" <> event.id

  # Events are stored in UTC; emails always show the Gurdwara's local time.
  # Plain dates (e.g. an event's `requested` day) have no zone and pass through.
  defp local(%DateTime{} = datetime), do: Timezone.utc_to_local(datetime)
  defp local(other), do: other

  def format_date(date) do
    Calendar.strftime(local(date), "%B %-d, %Y")
  end

  def format_time(time) do
    Calendar.strftime(local(time), "%-I:%M %p")
  end

  @doc "Time range for an event, or \"All day\"."
  def format_event_time(%{all_day: true}), do: "All day"

  def format_event_time(%{start: start, end: finish}),
    do: "#{format_time(start)} - #{format_time(finish)}"

  def format_date_range(start_date, end_date) do
    start_str = format_date(start_date)
    end_str = format_date(end_date)

    if start_str == end_str do
      start_str
    else
      "#{start_str} - #{end_str}"
    end
  end
end
