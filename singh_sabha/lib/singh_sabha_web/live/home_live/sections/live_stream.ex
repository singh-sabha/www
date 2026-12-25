defmodule SinghSabhaWeb.HomeLive.Sections.LiveStream do
  use Phoenix.Component
  use SinghSabhaWeb, :html

  alias SinghSabhaWeb.Helpers.{Colour, Timezone}

  @channel_url "https://www.youtube.com/@GurdwaraSinghSabhaVictoria"

  attr :status, :map, required: true, doc: "%{live:, upcoming:, recent:} from LiveStreamPoller"
  attr :playing, :string, default: nil, doc: "video id of a recording being played inline"
  attr :now, DateTime, required: true

  def section(assigns) do
    assigns =
      assigns
      |> assign(:live, assigns.status.live)
      |> assign(:upcoming, assigns.status.upcoming)
      |> assign(:recent, assigns.status.recent)
      |> assign(:channel_url, @channel_url)
      |> assign(
        :playing_video,
        Enum.find(assigns.status.recent, &(&1.video_id == assigns.playing))
      )

    ~H"""
    <section class="space-y-8" id="live-stream">
      <.section_header
        title={if @live, do: "Live now", else: "Live stream"}
        description="Join us virtually for our live services and events."
      >
        <:leading :if={@live}>
          <.live_dot />
        </:leading>
      </.section_header>

      <div class="space-y-6">
        <.live_card :if={@live} video={@live} now={@now} />
        <.upcoming_card :if={!@live && @upcoming} video={@upcoming} now={@now} />
        <.player_card :if={!@live && @playing_video} video={@playing_video} />

        <div :if={@recent != []} id="recent-recordings" class="space-y-3">
          <div class="flex items-baseline justify-between gap-4">
            <h3 class="font-semibold">Recent recordings</h3>
            <a
              href={@channel_url <> "/streams"}
              target="_blank"
              rel="noopener noreferrer"
              class="inline-flex items-center gap-1 text-sm text-base-content/60 hover:text-base-content"
            >
              View all on YouTube <.icon name="hero-arrow-top-right-on-square" class="size-3.5" />
            </a>
          </div>
          <div class="grid grid-cols-2 gap-3 sm:gap-4 md:grid-cols-3">
            <.recording_card
              :for={video <- @recent}
              video={video}
              active={video.video_id == @playing}
            />
          </div>
        </div>

        <div
          :if={!@live && !@upcoming && @recent == []}
          class="flex flex-col items-center justify-center gap-2 rounded-box"
        >
          <.icon name="hero-video-camera-slash" class="size-10 text-base-content/70" />
          <p class="text-sm text-base-content/60">No live stream currently</p>
          <p class="text-sm">
            <span class="text-base-content/60">Visit our</span>
            <a
              href={@channel_url}
              target="_blank"
              rel="noopener noreferrer"
              class="link link-primary inline-flex items-center gap-1"
            >
              YouTube channel <.icon name="hero-arrow-top-right-on-square" class="size-3" />
            </a>
            <span class="text-base-content/60">to watch past recordings.</span>
          </p>
        </div>
      </div>
    </section>
    """
  end

  attr :class, :string, default: "size-2"

  def live_dot(assigns) do
    ~H"""
    <span class={["relative flex shrink-0", @class]}>
      <span class={[
        "absolute inline-flex size-full animate-ping rounded-full opacity-75",
        Colour.dot_colour(:red)
      ]}>
      </span>
      <span class={["relative inline-flex size-full rounded-full", Colour.dot_colour(:red)]}></span>
    </span>
    """
  end

  attr :video, :map, required: true
  attr :now, DateTime, required: true

  defp live_card(assigns) do
    ~H"""
    <div
      id="live-stream-card"
      class="flex flex-col overflow-hidden rounded-lg border border-base-300 bg-base-100"
    >
      <div class="flex items-center gap-3 border-b border-base-300 p-4">
        <span class={["badge badge-sm shrink-0 gap-1.5 font-semibold", Colour.neutral_colour()]}>
          <.live_dot /> LIVE
        </span>
        <div class="min-w-0 flex-1">
          <h4 class="truncate font-semibold">{@video.title || "Live from the Darbar Sahib"}</h4>
          <p :if={live_meta(@video, @now) != []} class="text-xs text-base-content/60">
            {Enum.join(live_meta(@video, @now), " · ")}
          </p>
        </div>
        <.youtube_link video={@video} label="Watch on YouTube" />
      </div>
      <div class="aspect-video">
        <.embed video={@video} />
      </div>
    </div>
    """
  end

  attr :video, :map, required: true
  attr :now, DateTime, required: true

  defp upcoming_card(assigns) do
    local = Timezone.utc_to_local(assigns.video.scheduled_start)
    assigns = assign(assigns, :local, local)

    ~H"""
    <div
      id="upcoming-stream"
      class="flex items-center gap-4 rounded-lg border border-base-300 bg-base-100 p-4"
    >
      <div class="flex size-14 shrink-0 flex-col overflow-hidden rounded-lg border border-base-300">
        <span class="bg-primary py-0.5 text-center text-[10px] font-semibold uppercase tracking-wide text-primary-content">
          {Calendar.strftime(@local, "%b")}
        </span>
        <span class="flex flex-1 items-center justify-center text-lg font-bold">
          {@local.day}
        </span>
      </div>
      <div class="min-w-0 flex-1">
        <p class="text-xs text-base-content/60">
          <span class="font-medium uppercase tracking-wide">Next stream</span>
          · {starts_in(@video.scheduled_start, @now)}
        </p>
        <h4 class="truncate font-semibold">{@video.title || "Live stream"}</h4>
        <p class="text-sm text-base-content/60">
          {Calendar.strftime(@local, "%A, %B %-d · %-I:%M %p")}
        </p>
      </div>
      <.youtube_link video={@video} label="Get notified" icon="hero-bell" />
    </div>
    """
  end

  attr :video, :map, required: true

  defp player_card(assigns) do
    ~H"""
    <div
      id="recording-player"
      class="flex flex-col overflow-hidden rounded-lg border border-base-300 bg-base-100"
    >
      <div class="flex items-center gap-3 border-b border-base-300 p-4">
        <div class="min-w-0 flex-1">
          <h4 class="truncate font-semibold">{@video.title || "Live stream"}</h4>
          <p class="text-xs text-base-content/60">{recorded_on(@video)}</p>
        </div>
        <.youtube_link video={@video} label="Open on YouTube" />
        <button
          type="button"
          phx-click="close_recording"
          class="btn btn-ghost btn-sm btn-square"
          aria-label="Close player"
        >
          <.icon name="hero-x-mark" class="size-5" />
        </button>
      </div>
      <div class="aspect-video">
        <.embed video={@video} autoplay />
      </div>
    </div>
    """
  end

  attr :video, :map, required: true
  attr :active, :boolean, default: false

  defp recording_card(assigns) do
    ~H"""
    <button
      type="button"
      id={"recording-#{@video.video_id}"}
      phx-click="play_recording"
      phx-value-id={@video.video_id}
      aria-pressed={to_string(@active)}
      class="group flex flex-col overflow-hidden rounded-lg border border-base-300 bg-base-100 text-left transition hover:border-base-content/30 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-base-content"
    >
      <div class="relative aspect-video overflow-hidden bg-base-300">
        <img
          src={@video.thumbnail}
          alt=""
          loading="lazy"
          class="size-full scale-[1.34] object-cover transition-transform duration-300 group-hover:scale-[1.4]"
        />
        <div class={[
          "absolute inset-0 flex items-center justify-center transition",
          if(@active, do: "bg-black/50", else: "bg-black/0 group-hover:bg-black/30")
        ]}>
          <span class={[
            "flex size-10 items-center justify-center rounded-full bg-black/60 text-white transition",
            if(@active, do: "opacity-100", else: "opacity-0 group-hover:opacity-100")
          ]}>
            <.icon
              name={if @active, do: "hero-speaker-wave-mini", else: "hero-play-mini"}
              class="size-5"
            />
          </span>
        </div>
        <span
          :if={@video[:duration]}
          class="absolute right-1.5 bottom-1.5 rounded bg-black/75 px-1.5 py-0.5 text-[11px] font-medium tabular-nums text-white"
        >
          {format_duration(@video.duration)}
        </span>
      </div>
      <div class="space-y-0.5 p-3">
        <p class="line-clamp-1 text-sm font-medium">{recording_title(@video)}</p>
        <p class="text-xs text-base-content/60">{recording_subtitle(@video)}</p>
      </div>
    </button>
    """
  end

  attr :video, :map, required: true
  attr :label, :string, required: true
  attr :icon, :string, default: "hero-arrow-top-right-on-square"

  defp youtube_link(assigns) do
    ~H"""
    <a
      href={"https://www.youtube.com/watch?v=#{@video.video_id}"}
      target="_blank"
      rel="noopener noreferrer"
      class="btn btn-ghost btn-sm shrink-0"
    >
      <span class="hidden sm:inline">{@label}</span>
      <.icon name={@icon} class="size-4" />
    </a>
    """
  end

  attr :video, :map, required: true
  attr :autoplay, :boolean, default: false

  defp embed(assigns) do
    ~H"""
    <iframe
      class="size-full"
      src={"https://www.youtube.com/embed/#{@video.video_id}" <> if(@autoplay, do: "?autoplay=1", else: "")}
      title={@video.title || "Live stream"}
      allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share"
      referrerpolicy="strict-origin-when-cross-origin"
      allowfullscreen
    >
    </iframe>
    """
  end

  @doc false
  def live_meta(video, now) do
    [
      video[:actual_start] && "Started #{ago(video.actual_start, now)}",
      video[:viewers] && "#{video.viewers} watching"
    ]
    |> Enum.filter(& &1)
  end

  @doc false
  def starts_in(start, now) do
    minutes = div(DateTime.diff(start, now), 60)

    cond do
      minutes <= 0 -> "starting soon"
      minutes < 60 -> "in #{minutes} min"
      minutes < 24 * 60 -> "in #{div(minutes, 60)} h #{rem(minutes, 60)} min"
      true -> "in #{div(minutes, 24 * 60)} days"
    end
  end

  defp ago(start, now) do
    minutes = max(div(DateTime.diff(now, start), 60), 0)

    cond do
      minutes < 1 -> "just now"
      minutes < 60 -> "#{minutes} min ago"
      true -> "#{div(minutes, 60)} h #{rem(minutes, 60)} min ago"
    end
  end

  defp recorded_on(%{published: %DateTime{} = published}) do
    published |> Timezone.utc_to_local() |> Calendar.strftime("%a, %b %-d, %Y")
  end

  defp recorded_on(_), do: nil

  # Most streams keep YouTube's default "Live stream" title, which says nothing
  # in a grid of them, so those lead with the day instead.
  defp generic_title?(%{title: title}) when is_binary(title),
    do: String.match?(String.trim(title), ~r/^(live\s*stream|untitled)?$/i)

  defp generic_title?(_video), do: true

  defp recording_title(%{published: %DateTime{} = published} = video) do
    if generic_title?(video),
      do: published |> Timezone.utc_to_local() |> Calendar.strftime("%A, %B %-d"),
      else: video.title
  end

  defp recording_title(video), do: video[:title] || "Live stream"

  defp recording_subtitle(%{published: %DateTime{}} = video) do
    if generic_title?(video), do: "Live stream", else: recorded_on(video)
  end

  defp recording_subtitle(_video), do: nil

  @doc false
  def format_duration(seconds) do
    h = div(seconds, 3600)
    m = div(rem(seconds, 3600), 60)
    s = rem(seconds, 60)

    if h > 0,
      do: "#{h}:#{pad(m)}:#{pad(s)}",
      else: "#{m}:#{pad(s)}"
  end

  defp pad(n), do: n |> Integer.to_string() |> String.pad_leading(2, "0")
end
