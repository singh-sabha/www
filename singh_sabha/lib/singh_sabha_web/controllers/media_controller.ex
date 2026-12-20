defmodule SinghSabhaWeb.MediaController do
  @moduledoc """
  Serves gallery photos from object storage. Keys are unique per upload, so
  responses can be cached by browsers for a year.
  """
  use SinghSabhaWeb, :controller

  alias SinghSabha.Storage

  def show(conn, %{"path" => segments}) do
    key = Enum.join(segments, "/")

    with true <- allowed?(segments),
         {:ok, body, content_type} <- Storage.get(key) do
      conn
      |> put_resp_content_type(content_type, nil)
      |> put_resp_header("cache-control", "public, max-age=31536000, immutable")
      |> put_resp_header("x-content-type-options", "nosniff")
      |> send_resp(200, body)
    else
      _ -> send_resp(conn, 404, "Not found")
    end
  end

  defp allowed?(["gallery" | rest]) when rest != [],
    do: Enum.all?(rest, &(&1 not in ["", ".", ".."]))

  defp allowed?(_), do: false
end
