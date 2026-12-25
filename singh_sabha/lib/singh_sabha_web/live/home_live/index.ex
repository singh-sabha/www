defmodule SinghSabhaWeb.HomeLive.Index do
  use SinghSabhaWeb, :live_view

  alias SinghSabha.Events
  alias SinghSabhaWeb.Helpers.Timezone

  alias SinghSabhaWeb.HomeLive.Sections.{
    UpcomingEvents,
    Hero,
    Services,
    LiveStream,
    Donations
  }

  def render(assigns) do
    ~H"""
    <Hero.section />

    <.section_wrapper tinted>
      <Services.section event_types={@event_types} current_scope={@current_scope} />
    </.section_wrapper>
    <.section_wrapper>
      <UpcomingEvents.section upcoming={@upcoming} current_time={@current_time} />
    </.section_wrapper>
    <.section_wrapper tinted>
      <LiveStream.section status={@live_status} playing={@playing} now={@now_utc} />
    </.section_wrapper>
    <.section_wrapper>
      <Donations.section />
    </.section_wrapper>
    """
  end

  def mount(_params, _session, socket) do
    now = DateTime.now!(Timezone.local())

    if connected?(socket) do
      Phoenix.PubSub.subscribe(SinghSabha.PubSub, "events")
      Phoenix.PubSub.subscribe(SinghSabha.PubSub, SinghSabha.LiveStreamPoller.topic())
      Process.send_after(self(), :tick, Timezone.schedule_next_tick(now))
    end

    socket =
      socket
      |> assign(:page_title, "Home")
      |> assign(:current_time, now)
      |> assign(:live_status, SinghSabha.LiveStreamPoller.get_status())
      |> assign(:playing, nil)
      |> assign(:now_utc, DateTime.utc_now())
      |> assign(:event_types, Events.list_event_types(:public))
      |> upcoming_events()

    {:ok, socket}
  end

  slot :inner_block, required: true
  attr :tinted, :boolean, default: false

  defp section_wrapper(assigns) do
    ~H"""
    <div class={["border-t border-base-300", @tinted && "bg-base-200"]}>
      <div class="mx-auto max-w-5xl px-4 py-12 sm:px-6">
        {render_slot(@inner_block)}
      </div>
    </div>
    """
  end

  def handle_info(:tick, socket) do
    Process.send_after(self(), :tick, 30_000)

    {:noreply,
     socket
     |> assign(:current_time, DateTime.now!(Timezone.local()))
     |> assign(:now_utc, DateTime.utc_now())}
  end

  def handle_info({:live_stream_updated, status}, socket) do
    {:noreply,
     socket
     |> assign(:live_status, status)
     |> assign(:now_utc, DateTime.utc_now())}
  end

  def handle_info({:event_created, _event}, socket) do
    {:noreply, upcoming_events(socket)}
  end

  def handle_info({:event_updated, _event}, socket) do
    {:noreply, upcoming_events(socket)}
  end

  def handle_info({:event_deleted, _event}, socket) do
    {:noreply, upcoming_events(socket)}
  end

  def handle_info({:put_flash, kind, message}, socket) do
    {:noreply, put_flash(socket, kind, message)}
  end

  def handle_event("play_recording", %{"id" => id}, socket) do
    if Enum.any?(socket.assigns.live_status.recent, &(&1.video_id == id)) do
      {:noreply,
       socket
       |> assign(:playing, id)
       |> push_event("scroll-to", %{id: "recording-player"})}
    else
      {:noreply, socket}
    end
  end

  def handle_event("close_recording", _params, socket) do
    {:noreply, assign(socket, :playing, nil)}
  end

  defp upcoming_events(socket) do
    now = socket.assigns.current_time
    today = DateTime.to_date(now)

    # The next few events over the coming month, so a quiet week still shows something.
    upcoming =
      Events.list_events_between_dates(:public, today, Date.add(today, 30))
      |> Enum.reject(&(DateTime.compare(&1.end, now) == :lt))
      |> Enum.take(5)
      |> Enum.map(fn event ->
        %{
          event
          | start: Timezone.utc_to_local(event.start),
            end: Timezone.utc_to_local(event.end)
        }
      end)

    assign(socket, :upcoming, upcoming)
  end
end
