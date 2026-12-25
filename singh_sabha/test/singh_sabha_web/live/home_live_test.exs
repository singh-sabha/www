defmodule SinghSabhaWeb.HomeLiveTest do
  # The live stream status is a single shared cache, so these run one at a time.
  use SinghSabhaWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias SinghSabha.LiveStreamPoller

  @recording %{
    video_id: "rec1",
    title: "Gurpurb Guru Nanak Dev Ji",
    published: ~U[2026-11-27 07:00:24Z],
    thumbnail: "https://i.ytimg.com/vi/rec1/hqdefault.jpg",
    duration: 6435
  }

  setup do
    on_exit(fn -> LiveStreamPoller.put_status(%{}) end)
  end

  test "shows recent recordings and plays one inline", %{conn: conn} do
    LiveStreamPoller.put_status(%{recent: [@recording]})
    {:ok, view, _html} = live(conn, ~p"/")

    assert has_element?(view, "#recording-rec1", "Gurpurb Guru Nanak Dev Ji")
    assert has_element?(view, "#recording-rec1", "1:47:15")

    view |> element("#recording-rec1") |> render_click()
    assert has_element?(view, "#recording-player iframe[src*='embed/rec1?autoplay=1']")

    view |> element("#recording-player button[aria-label='Close player']") |> render_click()
    refute has_element?(view, "#recording-player")
  end

  test "shows the next scheduled stream", %{conn: conn} do
    start = DateTime.add(DateTime.utc_now(), 210, :minute)

    LiveStreamPoller.put_status(%{
      upcoming: %{video_id: "next", title: "Asa di Var", scheduled_start: start}
    })

    {:ok, view, _html} = live(conn, ~p"/")
    assert has_element?(view, "#upcoming-stream", "Asa di Var")
    assert has_element?(view, "#upcoming-stream", "in 3 h")
  end

  test "updates to live without a reload and shows viewers", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")
    refute has_element?(view, "#live-stream-card")

    LiveStreamPoller.put_status(%{
      live: %{
        video_id: "now",
        title: "Sukhmani Sahib Path",
        actual_start: DateTime.add(DateTime.utc_now(), -25, :minute),
        viewers: 34
      }
    })

    assert has_element?(view, "#live-stream-card", "34 watching")
    assert has_element?(view, "#live-stream-card", "Started 25 min ago")
    assert render(view) =~ "Live now"

    navbar = find_live_child(view, "navbar")
    assert has_element?(navbar, "#navbar-live")

    LiveStreamPoller.put_status(%{})
    refute has_element?(navbar, "#navbar-live")
  end

  describe "coming up" do
    import SinghSabha.EventsFixtures

    defp public_event(occasion, start) do
      event =
        event_fixture(%{occasion: occasion, start: start, end: DateTime.add(start, 1, :hour)})

      {:ok, event} =
        SinghSabha.Events.update_event(event, %{
          is_verified: true,
          is_deposit_paid: true,
          is_public: true
        })

      event
    end

    test "lists the next events over the coming month", %{conn: conn} do
      now = DateTime.utc_now(:second)
      public_event("Sukhmani Sahib this month", DateTime.add(now, 20, :day))
      public_event("Too far out", DateTime.add(now, 45, :day))
      public_event("Already over", DateTime.add(now, -3, :hour))

      {:ok, view, _html} = live(conn, ~p"/")

      assert has_element?(view, "#upcoming-list", "Sukhmani Sahib this month")
      refute has_element?(view, "#upcoming-list", "Too far out")
      refute has_element?(view, "#upcoming-list", "Already over")
    end

    test "says so when the month is empty", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/")
      assert has_element?(view, "#upcoming-events", "Nothing on the calendar")
    end
  end
end
