defmodule SinghSabha.YouTube do
  @moduledoc """
  Reads the Gurdwara's YouTube channel.

  The channel's RSS feed is free and needs no key, so it is the source for
  recent videos. Live and scheduled status comes from `videos.list`, which
  costs 1 quota unit per call (the old `search.list` approach cost 100).
  Without an API key we still return recordings, just no live status.

  The feed sometimes fails for hours (YouTube returns 503). With a key we then
  list the channel's uploads playlist through the API instead (1 quota unit).
  """

  import SweetXml

  @channel_id "UCtMxxM3Lr4qf8_EzrQORhQg"
  @feed_url "https://www.youtube.com/feeds/videos.xml"
  @videos_url "https://www.googleapis.com/youtube/v3/videos"
  @playlist_items_url "https://www.googleapis.com/youtube/v3/playlistItems"
  @hidden_titles ["Private video", "Deleted video"]
  @title_prefix ~r/^\s*Gurdwara Singh Sabha \(Victoria\) is live!\s*[-–:|]?\s*/i

  def channel_id, do: @channel_id

  @doc """
  Returns `{:ok, %{live: video | nil, upcoming: video | nil, recent: [video]}}`.
  """
  def fetch_status(opts \\ []) do
    key = Keyword.get(opts, :api_key, Application.get_env(:singh_sabha, :youtube_api_key))

    with {:ok, videos} <- fetch_videos(key) do
      videos =
        case fetch_details(Enum.map(videos, & &1.video_id), key) do
          {:ok, details} -> Enum.map(videos, &Map.merge(&1, Map.get(details, &1.video_id, %{})))
          {:error, _} -> videos
        end

      {:ok, summarize(videos, DateTime.utc_now())}
    end
  end

  @doc false
  def summarize(videos, now) do
    live = Enum.find(videos, &(&1[:status] == "live"))

    upcoming =
      videos
      |> Enum.filter(
        &((&1[:status] == "upcoming" and &1[:scheduled_start]) &&
            DateTime.compare(&1.scheduled_start, DateTime.add(now, -3600)) == :gt)
      )
      |> Enum.min_by(& &1.scheduled_start, DateTime, fn -> nil end)

    recent =
      videos
      |> Enum.reject(&(&1[:status] in ["live", "upcoming"]))
      |> Enum.take(6)

    %{live: live, upcoming: upcoming, recent: recent}
  end

  defp fetch_videos(key) do
    case fetch_feed() do
      {:ok, videos} -> {:ok, videos}
      {:error, _} = error when key in [nil, ""] -> error
      {:error, _} -> fetch_uploads(key)
    end
  end

  # Every channel's uploads playlist id is its channel id with "UC" swapped for "UU".
  defp fetch_uploads(key) do
    params = [
      part: "snippet,contentDetails",
      playlistId: "UU" <> String.slice(@channel_id, 2..-1//1),
      maxResults: 15,
      key: key
    ]

    case Req.get(@playlist_items_url, params: params, retry: false) do
      {:ok, %Req.Response{status: 200, body: %{"items" => items}}} -> {:ok, parse_uploads(items)}
      {:ok, %Req.Response{status: status}} -> {:error, "YouTube API returned status #{status}"}
      {:error, reason} -> {:error, "Failed to list YouTube uploads: #{inspect(reason)}"}
    end
  end

  @doc false
  def parse_uploads(items) do
    items
    |> Enum.map(fn item ->
      id = get_in(item, ["contentDetails", "videoId"]) || ""
      title = get_in(item, ["snippet", "title"]) || ""

      %{
        video_id: id,
        title: if(title in @hidden_titles, do: :hidden, else: clean_title(title)),
        published:
          parse_time(
            get_in(item, ["contentDetails", "videoPublishedAt"]) ||
              get_in(item, ["snippet", "publishedAt"])
          ),
        thumbnail: "https://i.ytimg.com/vi/#{id}/hqdefault.jpg"
      }
    end)
    |> Enum.reject(&(&1.video_id == "" or &1.title == :hidden))
  end

  def fetch_feed do
    case Req.get(@feed_url, params: [channel_id: @channel_id], retry: false) do
      {:ok, %Req.Response{status: 200, body: body}} when is_binary(body) -> parse_feed(body)
      {:ok, %Req.Response{status: status}} -> {:error, "YouTube feed returned status #{status}"}
      {:error, reason} -> {:error, "Failed to fetch YouTube feed: #{inspect(reason)}"}
    end
  end

  @doc false
  def parse_feed(xml) do
    entries =
      xml
      |> xpath(~x"//entry"l,
        video_id: ~x"./yt:videoId/text()"s,
        title: ~x"./title/text()"s,
        published: ~x"./published/text()"s
      )
      |> Enum.map(fn entry ->
        %{
          video_id: entry.video_id,
          title: clean_title(entry.title),
          published: parse_time(entry.published),
          thumbnail: "https://i.ytimg.com/vi/#{entry.video_id}/hqdefault.jpg"
        }
      end)
      |> Enum.reject(&(&1.video_id == ""))

    {:ok, entries}
  catch
    :exit, reason -> {:error, "Could not parse YouTube feed: #{inspect(reason)}"}
  end

  defp fetch_details(_ids, key) when key in [nil, ""], do: {:error, :no_api_key}
  defp fetch_details([], _key), do: {:ok, %{}}

  defp fetch_details(ids, key) do
    params = [
      part: "snippet,liveStreamingDetails,contentDetails",
      id: Enum.join(ids, ","),
      key: key
    ]

    case Req.get(@videos_url, params: params, retry: false) do
      {:ok, %Req.Response{status: 200, body: %{"items" => items}}} ->
        {:ok, Map.new(items, &{&1["id"], parse_details(&1)})}

      {:ok, %Req.Response{status: status}} ->
        {:error, "YouTube API returned status #{status}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc false
  def parse_details(item) do
    live = item["liveStreamingDetails"] || %{}

    %{
      status: get_in(item, ["snippet", "liveBroadcastContent"]) || "none",
      scheduled_start: parse_time(live["scheduledStartTime"]),
      actual_start: parse_time(live["actualStartTime"]),
      viewers: parse_int(live["concurrentViewers"]),
      duration: parse_duration(get_in(item, ["contentDetails", "duration"]))
    }
  end

  @doc false
  def clean_title(title) do
    case title
         |> String.replace(@title_prefix, "")
         |> String.replace(~r/\s+/, " ")
         |> String.trim() do
      "" -> nil
      rest -> rest
    end
  end

  defp parse_time(nil), do: nil
  defp parse_time(""), do: nil

  defp parse_time(value) do
    case DateTime.from_iso8601(value) do
      {:ok, dt, _} -> DateTime.truncate(dt, :second)
      _ -> nil
    end
  end

  defp parse_int(nil), do: nil

  defp parse_int(value) do
    case Integer.parse(to_string(value)) do
      {n, _} -> n
      :error -> nil
    end
  end

  @doc false
  # ISO 8601 durations such as "PT1H23M4S"; returns seconds. Live and upcoming
  # videos report "P0D".
  def parse_duration(nil), do: nil

  def parse_duration(value) do
    case Regex.run(~r/^P(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$/, value) do
      [_ | parts] ->
        [d, h, m, s] =
          parts
          |> Kernel.++(List.duplicate("", 4 - length(parts)))
          |> Enum.map(fn
            "" -> 0
            n -> String.to_integer(n)
          end)

        case d * 86_400 + h * 3600 + m * 60 + s do
          0 -> nil
          total -> total
        end

      _ ->
        nil
    end
  end
end
