defmodule SinghSabhaWeb.GalleryLiveTest do
  use SinghSabhaWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import SinghSabha.AccountsFixtures

  alias SinghSabha.{Gallery, Repo}
  alias SinghSabha.Accounts.User

  defp staff_conn(conn, role \\ "admin") do
    user = user_fixture() |> User.role_changeset(%{role: role}) |> Repo.update!()
    log_in_user(conn, user)
  end

  setup do
    {:ok, album} = Gallery.create_album(%{title: "Construction and Growth"})
    {:ok, photo} = Gallery.add_photo(album, "full", "thumb", %{caption: "Foundations"})
    {:ok, _empty} = Gallery.create_album(%{title: "Empty album"})
    %{album: album, photo: photo}
  end

  test "guests see photos but no staff controls or empty albums", %{conn: conn, photo: photo} do
    {:ok, view, _html} = live(conn, ~p"/gallery")

    assert has_element?(view, "#photo-#{photo.id} img[alt='Foundations']")
    refute has_element?(view, "#new-album")
    refute render(view) =~ "Empty album"

    assert render_click(view, "delete_photo", %{"id" => photo.id}) =~ "permission"
    assert Gallery.get_photo!(photo.id)
  end

  test "the photo viewer opens from the photo's id", %{conn: conn, photo: photo} do
    {:ok, view, _html} = live(conn, ~p"/gallery/#{photo.id}")
    assert has_element?(view, "#lightbox", "Construction and Growth")
    assert has_element?(view, "#lightbox", "Foundations")
  end

  test "mods can create an album", %{conn: conn} do
    {:ok, view, _html} = live(staff_conn(conn, "mod"), ~p"/gallery")

    view |> element("#new-album") |> render_click()

    view
    |> form("#album-form", album: %{title: "Vaisakhi 2027", description: "Nagar Kirtan"})
    |> render_submit()

    assert render(view) =~ "Vaisakhi 2027"
    assert Enum.any?(Gallery.list_albums(), &(&1.title == "Vaisakhi 2027"))
  end

  test "staff upload photos with thumbnails", %{conn: conn, album: album} do
    {:ok, view, _html} = live(staff_conn(conn), ~p"/gallery")
    view |> element("#upload-to-#{album.id}") |> render_click()

    photos =
      file_input(view, "#upload-form", :photos, [
        %{name: "a.jpg", content: "FULL-A", type: "image/jpeg"}
      ])

    thumbs =
      file_input(view, "#upload-form", :thumbs, [
        %{name: "a.jpg", content: "THUMB-A", type: "image/jpeg"}
      ])

    render_upload(thumbs, "a.jpg")
    render_upload(photos, "a.jpg")

    view |> form("#upload-form") |> render_submit()

    [_, new] = Gallery.get_album!(album.id).photos
    assert {:ok, "FULL-A", _} = SinghSabha.Storage.get(new.key)
    assert {:ok, "THUMB-A", _} = SinghSabha.Storage.get(new.thumb_key)
    assert has_element?(view, "#photo-#{new.id}")
  end

  test "staff edit captions and delete photos", %{conn: conn, photo: photo} do
    {:ok, view, _html} = live(staff_conn(conn), ~p"/gallery")

    refute has_element?(view, "#photo-#{photo.id} button[aria-label='Delete photo']")
    view |> element("#toggle-manage") |> render_click()
    assert has_element?(view, "#photo-#{photo.id} button[aria-label='Delete photo']")

    render_click(view, "edit_photo", %{"id" => photo.id})
    view |> form("#photo-form", photo: %{caption: "Raising the walls"}) |> render_submit()
    assert has_element?(view, "#photo-#{photo.id} img[alt='Raising the walls']")

    render_click(view, "delete_photo", %{"id" => photo.id})
    refute has_element?(view, "#photo-#{photo.id}")
  end

  test "media route serves stored photos and refuses other paths", %{conn: conn, photo: photo} do
    conn = get(conn, Gallery.photo_url(photo))
    assert response(conn, 200) == "full"
    assert get_resp_header(conn, "cache-control") == ["public, max-age=31536000, immutable"]

    assert build_conn() |> get("/media/gallery/nope.jpg") |> response(404)
    assert build_conn() |> get("/media/posters/x.jpg") |> response(404)
  end
end
