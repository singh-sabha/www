defmodule SinghSabha.Gallery.Seed do
  @moduledoc """
  Moves the construction photos that used to ship in `priv/static` into the
  gallery. Runs once on boot: it does nothing when any album already exists,
  and a Postgres advisory lock keeps clustered nodes from importing twice.
  """
  use Task, restart: :temporary
  require Logger

  import Ecto.Query

  alias SinghSabha.{Gallery, Repo}
  alias SinghSabha.Gallery.Album

  @lock_id 7_242_021
  @album %{
    title: "Construction and Growth",
    description:
      "A visual journey through the building of our Gurdwara: from the earliest foundations " <>
        "to the spaces where our sangat gathers today."
  }

  def start_link(_arg), do: Task.start_link(&run/0)

  def run do
    if Application.get_env(:singh_sabha, :import_gallery_seed, true) do
      Repo.transaction(
        fn ->
          Repo.query!("SELECT pg_advisory_xact_lock($1)", [@lock_id])
          if Repo.exists?(from(a in Album)), do: :skipped, else: import_photos(seed_dir())
        end,
        timeout: :timer.minutes(5)
      )
    end
  rescue
    error -> Logger.warning("Gallery seed import failed: #{Exception.message(error)}")
  end

  @doc false
  def import_photos(dir) do
    files = dir |> Path.join("*.jpeg") |> Path.wildcard() |> Enum.sort()

    if files == [] do
      :no_seed
    else
      {:ok, album} = Gallery.create_album(@album)

      Enum.each(files, fn path ->
        thumb = Path.join([dir, "thumbs", Path.basename(path)])
        thumb_body = if File.exists?(thumb), do: File.read!(thumb), else: File.read!(path)

        case Gallery.add_photo(album, File.read!(path), thumb_body) do
          {:ok, _} -> :ok
          {:error, reason} -> Repo.rollback(reason)
        end
      end)

      Logger.info("Imported #{length(files)} construction photos into the gallery")
      :imported
    end
  end

  defp seed_dir, do: Application.app_dir(:singh_sabha, "priv/gallery_seed/construction")
end
