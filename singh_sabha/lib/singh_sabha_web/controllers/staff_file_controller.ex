defmodule SinghSabhaWeb.StaffFileController do
  @moduledoc """
  Serves private uploads (Anand Karaj booking forms and ID copies) to admins and
  mods only. Never cached by shared caches.
  """
  use SinghSabhaWeb, :controller

  alias SinghSabha.Storage
  alias SinghSabhaWeb.Helpers.User

  def show(conn, %{"path" => segments}) do
    with true <- User.privileged?(conn.assigns[:current_scope]),
         true <- allowed?(segments),
         {:ok, body, content_type} <- Storage.get(Enum.join(segments, "/")) do
      conn
      |> put_resp_content_type(content_type, nil)
      |> put_resp_header("cache-control", "private, no-store")
      |> put_resp_header("x-content-type-options", "nosniff")
      |> put_resp_header("content-disposition", "inline")
      |> send_resp(200, body)
    else
      _ -> send_resp(conn, 404, "Not found")
    end
  end

  defp allowed?(["anand-karaj" | rest]) when rest != [],
    do: Enum.all?(rest, &(&1 not in ["", ".", ".."]))

  defp allowed?(_), do: false
end
