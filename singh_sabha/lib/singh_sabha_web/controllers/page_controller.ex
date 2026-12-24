defmodule SinghSabhaWeb.PageController do
  use SinghSabhaWeb, :controller

  @doc "Any path no other route matched: the 404 page, with a real 404 status."
  def not_found(conn, _params) do
    conn
    |> put_status(:not_found)
    |> put_root_layout(html: {SinghSabhaWeb.Layouts, :root})
    |> put_layout(false)
    |> put_view(SinghSabhaWeb.ErrorHTML)
    |> assign(:page_title, "Page not found")
    |> render(:"404")
  end
end
