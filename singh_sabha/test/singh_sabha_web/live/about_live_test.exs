defmodule SinghSabhaWeb.AboutLiveTest do
  use SinghSabhaWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "shows the history timeline, principles and documents", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/about")

    assert has_element?(view, "#history-timeline li", "January 25, 1998")
    assert has_element?(view, "#principles h3", "Langar tradition")
    assert has_element?(view, "#history-timeline li", "2024")
    refute has_element?(view, "#visit")
  end
end
