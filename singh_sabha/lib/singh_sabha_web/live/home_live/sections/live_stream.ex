defmodule SinghSabhaWeb.HomeLive.Sections.LiveStream do
  use Phoenix.Component
  use SinghSabhaWeb, :html

  alias SinghSabhaWeb.Helpers.Colour

  @channel_id "UCtMxxM3Lr4qf8_EzrQORhQg"

  attr :live_stream, :map, default: nil

  def section(assigns) do
    ~H"""
    <section class="space-y-8" id="live-stream">
      <.section_header
        title={if @live_stream, do: "Currently Live", else: "Live Stream"}
        description="Join us virtually for our live services and events."
      >
        <:leading :if={@live_stream}>
          <div class="inline-grid *:[grid-area:1/1]">
            <div class={["status animate-ping", Colour.dot_colour(:red)]}></div>
            <div class={["status", Colour.dot_colour(:red)]}></div>
          </div>
        </:leading>
      </.section_header>

      <%= if @live_stream do %>
        <.live_stream_card live_stream={@live_stream} />
      <% else %>
        <div class="flex flex-col items-center justify-center gap-2 rounded-box">
          <.icon name="hero-video-camera-slash" class="size-10 text-base-content/70" />
          <p class="text-sm text-base-content/60">No live stream currently</p>
          <p class="text-sm">
            <span class="text-base-content/60">Visit our</span>
            <a
              href="https://www.youtube.com/@GurdwaraSinghSabhaVictoria"
              target="_blank"
              rel="noopener noreferrer"
              class="link link-primary inline-flex items-center gap-1"
            >
              YouTube channel <.icon name="hero-arrow-top-right-on-square" class="size-3" />
            </a>
            <span class="text-base-content/60">to watch past recordings.</span>
          </p>
        </div>
      <% end %>
    </section>
    """
  end

  attr :live_stream, :map, required: true

  defp live_stream_card(assigns) do
    ~H"""
    <div class="mx-auto flex max-w-4xl flex-col overflow-hidden rounded-md border border-base-300 bg-base-100">
      <div class="flex items-center gap-3 border-b border-base-300 p-4">
        <span class={["badge badge-sm shrink-0 gap-1.5 font-semibold", Colour.neutral_colour()]}>
          <span class="relative flex size-2">
            <span class={[
              "absolute inline-flex size-full animate-ping rounded-full opacity-75",
              Colour.dot_colour(:red)
            ]}>
            </span>
            <span class={["relative inline-flex size-2 rounded-full", Colour.dot_colour(:red)]}>
            </span>
          </span>
          LIVE
        </span>
        <h4 class="min-w-0 flex-1 truncate font-semibold">{@live_stream.title}</h4>
        <a
          href={"https://www.youtube.com/watch?v=#{@live_stream.video_id}"}
          target="_blank"
          rel="noopener noreferrer"
          class="btn btn-ghost btn-sm shrink-0"
        >
          <span class="hidden sm:inline">Watch on YouTube</span>
          <.icon name="hero-arrow-top-right-on-square" class="size-4" />
        </a>
      </div>
      <div class="aspect-video">
        <iframe
          class="w-full h-full"
          src={"https://www.youtube.com/embed/#{@live_stream.video_id}"}
          title={@live_stream.title}
          allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share"
          referrerpolicy="strict-origin-when-cross-origin"
          allowfullscreen
        >
        </iframe>
      </div>
    </div>
    """
  end

  def fetch_live_stream do
    youtube_api_key = Application.get_env(:singh_sabha, :youtube_api_key)

    case Req.get("https://www.googleapis.com/youtube/v3/search",
           params: %{
             part: "snippet",
             channelId: @channel_id,
             eventType: "live",
             type: "video",
             key: youtube_api_key
           }
         ) do
      {:ok, %Req.Response{status: 200, body: %{"items" => [live_stream | _]}}} ->
        {:ok,
         %{
           title: get_in(live_stream, ["snippet", "title"]),
           video_id: get_in(live_stream, ["id", "videoId"]),
           description: get_in(live_stream, ["snippet", "description"]),
           thumbnails: get_in(live_stream, ["snippet", "thumbnails"])
         }}

      {:ok, %Req.Response{status: 200, body: %{"items" => []}}} ->
        {:ok, nil}

      {:ok, %Req.Response{status: status}} ->
        {:error, "YouTube API returned status #{status}"}

      {:error, reason} ->
        {:error, "Failed to fetch live stream: #{inspect(reason)}"}
    end
  end
end
