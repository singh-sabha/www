defmodule SinghSabhaWeb.ErrorHTMLTest do
  use SinghSabhaWeb.ConnCase, async: true

  # Bring render_to_string/4 for testing custom views
  import Phoenix.Template, only: [render_to_string: 4]

  test "renders 404.html" do
    html = render_to_string(SinghSabhaWeb.ErrorHTML, "404", "html", [])
    assert html =~ "We couldn&#39;t find that page"
    assert html =~ ~s(href="/calendar")
  end

  test "renders 500.html" do
    assert render_to_string(SinghSabhaWeb.ErrorHTML, "500", "html", []) =~ "Something went wrong"
  end

  test "other errors fall back to the status message" do
    assert render_to_string(SinghSabhaWeb.ErrorHTML, "403", "html", []) == "Forbidden"
  end

  test "an unknown path gets the 404 page with a 404 status", %{conn: conn} do
    conn = get(conn, "/no-such-page")
    assert html_response(conn, 404) =~ "We couldn&#39;t find that page"
  end
end
