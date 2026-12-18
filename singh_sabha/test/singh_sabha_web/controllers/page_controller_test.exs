defmodule SinghSabhaWeb.PageControllerTest do
  use SinghSabhaWeb.ConnCase

  test "GET /", %{conn: conn} do
    conn = get(conn, ~p"/")
    assert html_response(conn, 200) =~ "Gurdwara Singh Sabha"
  end
end
