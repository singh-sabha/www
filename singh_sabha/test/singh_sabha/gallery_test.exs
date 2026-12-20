defmodule SinghSabha.GalleryTest do
  use SinghSabha.DataCase, async: true

  alias SinghSabha.{Gallery, Storage}
  alias SinghSabha.Gallery.Seed

  defp album(title \\ "Vaisakhi"), do: elem(Gallery.create_album(%{title: title}), 1)

  test "albums are created in order and can be reordered" do
    a = album("First")
    b = album("Second")
    assert Enum.map(Gallery.list_albums(), & &1.title) == ["First", "Second"]

    Gallery.move_album(b, :up)
    assert Enum.map(Gallery.list_albums(), & &1.title) == ["Second", "First"]

    assert {:ok, :unchanged} = Gallery.move_album(Gallery.get_album!(b.id), :up)
    assert {:error, changeset} = Gallery.create_album(%{title: "  "})
    assert "can't be blank" in errors_on(changeset).title
    _ = a
  end

  test "add_photo stores both files and delete_photo removes them" do
    album = album()
    {:ok, photo} = Gallery.add_photo(album, "full-bytes", "thumb-bytes")

    assert {:ok, "full-bytes", "image/jpeg"} = Storage.get(photo.key)
    assert {:ok, "thumb-bytes", "image/jpeg"} = Storage.get(photo.thumb_key)
    assert Gallery.photo_url(photo) == "/media/" <> photo.key

    {:ok, _} = Gallery.delete_photo(photo)
    assert {:error, :not_found} = Storage.get(photo.key)
    assert {:error, :not_found} = Storage.get(photo.thumb_key)
  end

  test "photos keep upload order and can be moved" do
    album = album()
    {:ok, one} = Gallery.add_photo(album, "1", "1")
    {:ok, two} = Gallery.add_photo(album, "2", "2")

    assert Enum.map(Gallery.get_album!(album.id).photos, & &1.id) == [one.id, two.id]
    Gallery.move_photo(two, :up)
    assert Enum.map(Gallery.get_album!(album.id).photos, & &1.id) == [two.id, one.id]
  end

  test "deleting an album removes its photos' files" do
    album = album()
    {:ok, photo} = Gallery.add_photo(album, "full", "thumb")

    {:ok, _} = Gallery.delete_album(album)
    assert Gallery.list_albums() == []
    assert {:error, :not_found} = Storage.get(photo.key)
  end

  test "captions are trimmed and blank ones cleared" do
    {:ok, photo} = Gallery.add_photo(album(), "f", "t")
    {:ok, photo} = Gallery.update_photo(photo, %{caption: "  Laying the foundation "})
    assert photo.caption == "Laying the foundation"
    {:ok, photo} = Gallery.update_photo(photo, %{caption: "   "})
    assert photo.caption == nil
  end

  test "the seed import creates the construction album from a folder" do
    dir = Path.join(System.tmp_dir!(), "gallery-seed-#{System.unique_integer([:positive])}")
    File.mkdir_p!(Path.join(dir, "thumbs"))
    File.write!(Path.join(dir, "a.jpeg"), "full-a")
    File.write!(Path.join([dir, "thumbs", "a.jpeg"]), "thumb-a")
    File.write!(Path.join(dir, "b.jpeg"), "full-b")
    on_exit(fn -> File.rm_rf!(dir) end)

    assert :imported = Seed.import_photos(dir)
    [album] = Gallery.list_albums()
    assert album.title == "Construction and Growth"
    assert [a, b] = album.photos
    assert {:ok, "thumb-a", _} = Storage.get(a.thumb_key)
    # No thumbnail on disk: the full image stands in.
    assert {:ok, "full-b", _} = Storage.get(b.thumb_key)
  end
end
