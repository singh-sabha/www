defmodule SinghSabha.Gallery do
  @moduledoc """
  Photo albums. Photo files live in object storage (`SinghSabha.Storage`);
  the database holds albums, ordering and captions.
  """
  import Ecto.Query
  require Logger

  alias SinghSabha.Repo
  alias SinghSabha.Storage
  alias SinghSabha.Gallery.{Album, Photo}

  @topic "gallery"

  def subscribe, do: Phoenix.PubSub.subscribe(SinghSabha.PubSub, @topic)

  defp broadcast(result) do
    with {:ok, _} <- result do
      Phoenix.PubSub.broadcast(SinghSabha.PubSub, @topic, :gallery_updated)
    end

    result
  end

  ## Albums

  @doc "All albums in display order, with their photos."
  def list_albums do
    Album
    |> order_by([a], asc: a.position, asc: a.id)
    |> preload(:photos)
    |> Repo.all()
  end

  def get_album!(id), do: Album |> preload(:photos) |> Repo.get!(id)

  def change_album(%Album{} = album, attrs \\ %{}), do: Album.changeset(album, attrs)

  def create_album(attrs) do
    position = (Repo.one(from a in Album, select: max(a.position)) || -1) + 1

    %Album{position: position}
    |> Album.changeset(attrs)
    |> Repo.insert()
    |> broadcast()
  end

  def update_album(%Album{} = album, attrs) do
    album
    |> Album.changeset(attrs)
    |> Repo.update()
    |> broadcast()
  end

  @doc "Deletes an album, its photos and their stored files."
  def delete_album(%Album{} = album) do
    album = Repo.preload(album, :photos)

    case Repo.delete(album) do
      {:ok, album} ->
        Enum.each(album.photos, &delete_files/1)
        broadcast({:ok, album})

      error ->
        error
    end
  end

  @doc "Swaps an album with its neighbour. `direction` is `:up` or `:down`."
  def move_album(%Album{} = album, direction) do
    albums = list_albums()
    swap_with_neighbour(albums, album.id, direction, Album)
  end

  ## Photos

  def get_photo!(id), do: Repo.get!(Photo, id)

  def change_photo(%Photo{} = photo, attrs \\ %{}), do: Photo.caption_changeset(photo, attrs)

  def update_photo(%Photo{} = photo, attrs) do
    photo
    |> Photo.caption_changeset(attrs)
    |> Repo.update()
    |> broadcast()
  end

  @doc """
  Stores a photo and its thumbnail, then adds it to the end of the album.
  Both are JPEG binaries.
  """
  def add_photo(%Album{} = album, full, thumb, attrs \\ %{}) do
    id = Ecto.UUID.generate()
    key = "gallery/#{album.id}/#{id}.jpg"
    thumb_key = "gallery/#{album.id}/#{id}-thumb.jpg"

    with :ok <- Storage.put(key, full, "image/jpeg"),
         :ok <- Storage.put(thumb_key, thumb, "image/jpeg") do
      position =
        (Repo.one(from p in Photo, where: p.album_id == ^album.id, select: max(p.position)) ||
           -1) + 1

      %Photo{album_id: album.id, key: key, thumb_key: thumb_key, position: position}
      |> Photo.caption_changeset(attrs)
      |> Repo.insert()
      |> broadcast()
    else
      {:error, reason} ->
        Storage.delete(key)
        Logger.warning("Could not store gallery photo: #{inspect(reason)}")
        {:error, :storage}
    end
  end

  def delete_photo(%Photo{} = photo) do
    case Repo.delete(photo) do
      {:ok, photo} ->
        delete_files(photo)
        broadcast({:ok, photo})

      error ->
        error
    end
  end

  @doc "Swaps a photo with its neighbour in the album. `direction` is `:up` or `:down`."
  def move_photo(%Photo{} = photo, direction) do
    photos =
      Repo.all(
        from p in Photo, where: p.album_id == ^photo.album_id, order_by: [p.position, p.id]
      )

    swap_with_neighbour(photos, photo.id, direction, Photo)
  end

  defp swap_with_neighbour(items, id, direction, schema) do
    index = Enum.find_index(items, &(&1.id == id))
    other_index = if direction == :up, do: index - 1, else: index + 1

    if index && other_index >= 0 && other_index < length(items) do
      # Renumber everything so duplicate positions can't stall a swap.
      ids =
        items
        |> Enum.map(& &1.id)
        |> List.replace_at(index, Enum.at(items, other_index).id)
        |> List.replace_at(other_index, id)

      Repo.transaction(fn ->
        ids
        |> Enum.with_index()
        |> Enum.each(fn {item_id, position} ->
          Repo.update_all(from(x in schema, where: x.id == ^item_id), set: [position: position])
        end)
      end)
      |> broadcast()
    else
      {:ok, :unchanged}
    end
  end

  defp delete_files(%Photo{key: key, thumb_key: thumb_key}) do
    Storage.delete(key)
    Storage.delete(thumb_key)
  end

  ## URLs

  def photo_url(%Photo{key: key}), do: "/media/" <> key
  def thumb_url(%Photo{thumb_key: key}), do: "/media/" <> key
end
