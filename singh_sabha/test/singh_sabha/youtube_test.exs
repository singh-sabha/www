defmodule SinghSabha.YouTubeTest do
  use ExUnit.Case, async: true

  alias SinghSabha.YouTube

  @feed File.read!("test/support/fixtures/youtube/feed.xml")

  test "parse_feed/1 reads video ids, dates and thumbnails from the channel feed" do
    assert {:ok, [first | _] = videos} = YouTube.parse_feed(@feed)
    assert length(videos) == 3
    assert first.video_id == "SAPVVwevqhg"
    assert first.title == nil
    assert first.published == ~U[2026-12-20 15:49:18Z]
    assert first.thumbnail == "https://i.ytimg.com/vi/SAPVVwevqhg/hqdefault.jpg"
  end

  test "parse_uploads/1 reads the uploads playlist and skips private videos" do
    items = [
      %{
        "snippet" => %{
          "title" => "Gurdwara Singh Sabha (Victoria) is live! Sukhmani Sahib",
          "publishedAt" => "2026-12-20T18:00:00Z"
        },
        "contentDetails" => %{"videoId" => "abc123", "videoPublishedAt" => "2026-12-20T17:00:00Z"}
      },
      %{
        "snippet" => %{"title" => "Private video", "publishedAt" => "2026-12-19T18:00:00Z"},
        "contentDetails" => %{"videoId" => "hidden1"}
      }
    ]

    assert [video] = SinghSabha.YouTube.parse_uploads(items)
    assert video.video_id == "abc123"
    assert video.title == "Sukhmani Sahib"
    assert video.published == ~U[2026-12-20 17:00:00Z]
    assert video.thumbnail == "https://i.ytimg.com/vi/abc123/hqdefault.jpg"
  end

  test "clean_title/1 drops the channel's default prefix" do
    assert YouTube.clean_title("Gurdwara Singh Sabha (Victoria) is live!") == nil

    assert YouTube.clean_title("Gurdwara Singh Sabha (Victoria) is live! Gurpurb  Bhog") ==
             "Gurpurb Bhog"

    assert YouTube.clean_title("Kirtan Darbar") == "Kirtan Darbar"
  end

  test "parse_details/1 reads live status, times, viewers and duration" do
    details =
      YouTube.parse_details(%{
        "snippet" => %{"liveBroadcastContent" => "live"},
        "liveStreamingDetails" => %{
          "actualStartTime" => "2026-12-20T16:00:00Z",
          "concurrentViewers" => "34"
        },
        "contentDetails" => %{"duration" => "P0D"}
      })

    assert details.status == "live"
    assert details.actual_start == ~U[2026-12-20 16:00:00Z]
    assert details.viewers == 34
    assert details.duration == nil

    assert YouTube.parse_duration("PT1H23M4S") == 4984
    assert YouTube.parse_duration("PT45M") == 2700
  end

  test "summarize/2 splits live, the next scheduled stream and recordings" do
    now = ~U[2026-12-20 18:00:00Z]

    videos = [
      %{video_id: "live", status: "live"},
      %{video_id: "later", status: "upcoming", scheduled_start: ~U[2026-12-22 18:00:00Z]},
      %{video_id: "soon", status: "upcoming", scheduled_start: ~U[2026-12-21 12:00:00Z]},
      %{video_id: "stale", status: "upcoming", scheduled_start: ~U[2026-12-01 12:00:00Z]},
      %{video_id: "old", status: "none"},
      %{video_id: "no-key"}
    ]

    summary = YouTube.summarize(videos, now)

    assert summary.live.video_id == "live"
    assert summary.upcoming.video_id == "soon"
    assert Enum.map(summary.recent, & &1.video_id) == ["old", "no-key"]
  end
end
