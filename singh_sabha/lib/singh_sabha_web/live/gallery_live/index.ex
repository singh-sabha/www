defmodule SinghSabhaWeb.GalleryLive.Index do
  use SinghSabhaWeb, :live_view
  use SinghSabhaWeb, :html

  alias SinghSabha.Gallery
  alias SinghSabha.Gallery.{Album, Photo}
  alias SinghSabhaWeb.Components.Modals.ViewImage
  alias SinghSabhaWeb.Helpers.{Colour, User}

  @max_photos 30

  def render(assigns) do
    ~H"""
    <div class="space-y-8">
      <div class="flex flex-wrap items-end justify-between gap-4">
        <div class="space-y-1">
          <h1 class="text-3xl font-semibold tracking-tight">Gallery</h1>
          <p class="text-sm text-base-content/60">
            Moments from the life of our Gurdwara and sangat.
          </p>
        </div>
        <div :if={@staff?} class="flex items-center gap-2">
          <.button
            id="toggle-manage"
            phx-click="toggle_manage"
            aria-pressed={to_string(@managing?)}
            class={["btn btn-sm", @managing? && "btn-active"]}
          >
            <.icon
              name={if @managing?, do: "hero-check", else: "hero-adjustments-horizontal"}
              class="size-4"
            />
            {if @managing?, do: "Done", else: "Manage photos"}
          </.button>
          <.button id="new-album" phx-click="new_album" class="btn btn-primary btn-sm">
            <.icon name="hero-plus" class="size-4" /> New album
          </.button>
        </div>
      </div>

      <div
        :if={@visible_albums == []}
        class="flex flex-col items-center justify-center gap-2 py-12 text-center"
      >
        <.icon name="hero-photo" class="size-10 text-base-content/40" />
        <p class="text-sm text-base-content/60">No photos yet.</p>
      </div>

      <section
        :for={{album, index} <- Enum.with_index(@visible_albums)}
        id={"album-#{album.id}"}
        class="space-y-4"
        aria-labelledby={"album-title-#{album.id}"}
      >
        <div class="flex flex-col gap-3 rounded-md border border-base-300 p-4 sm:flex-row sm:items-start">
          <div class="min-w-0 flex-1 space-y-2">
            <div class="flex flex-wrap items-center gap-2">
              <h2 id={"album-title-#{album.id}"} class="text-lg font-semibold tracking-tight">
                {album.title}
              </h2>
              <span class={["badge badge-sm tabular-nums", Colour.neutral_colour()]}>
                {photo_count(album.photos)}
              </span>
            </div>
            <p :if={album.description} class="text-sm text-base-content/70">
              {album.description}
            </p>
          </div>

          <div :if={@staff?} class="flex shrink-0 items-center gap-1">
            <.button
              id={"upload-to-#{album.id}"}
              phx-click="open_upload"
              phx-value-id={album.id}
              class="btn btn-sm"
            >
              <.icon name="hero-arrow-up-tray" class="size-4" /> Upload
            </.button>
            <div class="dropdown dropdown-end">
              <div
                tabindex="0"
                role="button"
                class="btn btn-ghost btn-sm btn-square"
                aria-label={"More actions for #{album.title}"}
              >
                <.icon name="hero-ellipsis-horizontal" class="size-5" />
              </div>
              <ul
                tabindex="0"
                class="menu menu-sm dropdown-content z-10 mt-1 w-44 rounded-box border border-base-300 bg-base-100 p-1 shadow"
              >
                <li>
                  <button type="button" phx-click="edit_album" phx-value-id={album.id}>
                    <.icon name="hero-pencil-square" class="size-4" /> Edit details
                  </button>
                </li>
                <li :if={index > 0}>
                  <button
                    type="button"
                    phx-click="move_album"
                    phx-value-id={album.id}
                    phx-value-dir="up"
                  >
                    <.icon name="hero-arrow-up" class="size-4" /> Move up
                  </button>
                </li>
                <li :if={index < length(@visible_albums) - 1}>
                  <button
                    type="button"
                    phx-click="move_album"
                    phx-value-id={album.id}
                    phx-value-dir="down"
                  >
                    <.icon name="hero-arrow-down" class="size-4" /> Move down
                  </button>
                </li>
                <li>
                  <button
                    type="button"
                    id={"delete-album-#{album.id}"}
                    phx-click="delete_album"
                    phx-value-id={album.id}
                    data-confirm={"Delete “#{album.title}” and its #{photo_count(album.photos)}? This can't be undone."}
                    class="text-error"
                  >
                    <.icon name="hero-trash" class="size-4" /> Delete album
                  </button>
                </li>
              </ul>
            </div>
          </div>
        </div>

        <button
          :if={@staff? && album.photos == []}
          type="button"
          phx-click="open_upload"
          phx-value-id={album.id}
          class="flex w-full flex-col items-center justify-center gap-2 rounded-md border border-dashed border-base-300 py-10 text-sm text-base-content/60 transition hover:border-base-content/40 hover:text-base-content"
        >
          <.icon name="hero-arrow-up-tray" class="size-6" /> Upload the first photos
        </button>

        <div
          :if={album.photos != []}
          id={"gallery-grid-#{album.id}"}
          class="grid grid-cols-2 gap-2 sm:grid-cols-3 lg:grid-cols-4"
        >
          <div
            :for={{photo, i} <- Enum.with_index(album.photos, 1)}
            id={"photo-#{photo.id}"}
            class="group relative aspect-[4/3] overflow-hidden rounded-md bg-base-200"
          >
            <.link
              patch={~p"/gallery/#{photo.id}"}
              class="block size-full"
              aria-label={"Open photo #{i} of #{length(album.photos)} in #{album.title}"}
            >
              <img
                src={Gallery.thumb_url(photo)}
                alt={alt_text(album, photo, i)}
                loading="lazy"
                decoding="async"
                class="size-full scale-[1.08] object-cover transition-transform duration-300 group-hover:scale-[1.14]"
              />
              <span class="pointer-events-none absolute inset-0 bg-black/0 transition-colors group-hover:bg-black/20">
              </span>
              <span class="pointer-events-none absolute right-2 bottom-2 flex size-8 items-center justify-center rounded-full bg-black/50 text-white opacity-0 transition-opacity group-hover:opacity-100">
                <.icon name="hero-arrows-pointing-out" class="size-4" />
              </span>
            </.link>

            <div :if={@managing?} class="absolute top-1.5 right-1.5 flex gap-1">
              <.photo_action
                :if={i > 1}
                icon="hero-arrow-left-mini"
                label="Move earlier"
                event="move_photo"
                id={photo.id}
                dir="up"
              />
              <.photo_action
                :if={i < length(album.photos)}
                icon="hero-arrow-right-mini"
                label="Move later"
                event="move_photo"
                id={photo.id}
                dir="down"
              />
              <.photo_action
                icon="hero-pencil-mini"
                label="Edit caption"
                event="edit_photo"
                id={photo.id}
              />
              <.photo_action
                icon="hero-trash-mini"
                label="Delete photo"
                event="delete_photo"
                id={photo.id}
                confirm="Delete this photo? This can't be undone."
              />
            </div>
          </div>
        </div>
      </section>

      <div
        :if={@live_action == :show && @selected}
        id="lightbox-container"
        phx-window-keydown={JS.patch(~p"/gallery")}
        phx-key="escape"
        phx-mounted={JS.add_class("overflow-hidden", to: "body")}
        phx-remove={JS.remove_class("overflow-hidden", to: "body")}
      >
        <.live_component
          module={ViewImage}
          id="view_image_modal"
          image={@selected.image}
          images={@selected.images}
          album={@selected.album.title}
        />
      </div>

      <div
        :if={@modal}
        id="gallery-modal"
        class="modal modal-open overflow-y-auto"
        phx-window-keydown="close_modal"
        phx-key="escape"
      >
        <.album_form :if={elem(@modal, 0) in [:new_album, :edit_album]} form={@form} modal={@modal} />
        <.photo_form :if={elem(@modal, 0) == :edit_photo} form={@form} />
        <.upload_form
          :if={elem(@modal, 0) == :upload}
          album={elem(@modal, 1)}
          uploads={@uploads}
          max={@max_photos}
        />
      </div>
    </div>
    """
  end

  attr :icon, :string, required: true
  attr :label, :string, required: true
  attr :event, :string, required: true
  attr :id, :integer, required: true
  attr :dir, :string, default: nil
  attr :confirm, :string, default: nil

  defp photo_action(assigns) do
    ~H"""
    <button
      type="button"
      phx-click={@event}
      phx-value-id={@id}
      phx-value-dir={@dir}
      data-confirm={@confirm}
      aria-label={@label}
      title={@label}
      class="flex size-7 items-center justify-center rounded-full bg-black/60 text-white backdrop-blur-sm transition hover:bg-black/80"
    >
      <.icon name={@icon} class="size-4" />
    </button>
    """
  end

  attr :form, :any, required: true
  attr :modal, :any, required: true

  defp album_form(assigns) do
    ~H"""
    <.modal_frame
      title={if elem(@modal, 0) == :new_album, do: "New Album", else: "Edit Album"}
      subtitle="Albums group photos on the gallery page."
      on_close={JS.push("close_modal")}
    >
      <.form for={@form} id="album-form" phx-change="validate_album" phx-submit="save_album">
        <.modal_body class="space-y-1">
          <.input field={@form[:title]} label="Title" placeholder="Vaisakhi 2027" required />
          <.input
            field={@form[:description]}
            type="textarea"
            label="Description"
            placeholder="Optional. A sentence or two about these photos."
          />
        </.modal_body>
        <.modal_footer>
          <.button type="button" class="btn btn-ghost" phx-click="close_modal">Cancel</.button>
          <.button class="btn btn-primary" phx-disable-with="Saving...">
            {if elem(@modal, 0) == :new_album, do: "Create album", else: "Save changes"}
          </.button>
        </.modal_footer>
      </.form>
    </.modal_frame>
    """
  end

  attr :form, :any, required: true

  defp photo_form(assigns) do
    ~H"""
    <.modal_frame
      title="Edit Caption"
      subtitle="Shown in the photo viewer and read out by screen readers."
      on_close={JS.push("close_modal")}
    >
      <.form for={@form} id="photo-form" phx-submit="save_photo">
        <.modal_body>
          <.input field={@form[:caption]} label="Caption" placeholder="Laying the foundation" />
        </.modal_body>
        <.modal_footer>
          <.button type="button" class="btn btn-ghost" phx-click="close_modal">Cancel</.button>
          <.button class="btn btn-primary" phx-disable-with="Saving...">Save changes</.button>
        </.modal_footer>
      </.form>
    </.modal_frame>
    """
  end

  attr :album, Album, required: true
  attr :uploads, :map, required: true
  attr :max, :integer, required: true

  defp upload_form(assigns) do
    entries = assigns.uploads.photos.entries

    assigns =
      assigns
      |> assign(:entries, entries)
      |> assign(
        :ready?,
        entries != [] &&
          Enum.all?(entries ++ assigns.uploads.thumbs.entries, & &1.done?)
      )
      |> assign(
        :errors,
        upload_errors(assigns.uploads.photos) ++
          Enum.flat_map(entries, &upload_errors(assigns.uploads.photos, &1))
      )

    ~H"""
    <.modal_frame
      title="Upload Photos"
      subtitle={"Add photos to “#{@album.title}”. They're resized in your browser before uploading."}
      on_close={JS.push("close_modal")}
      size="lg"
    >
      <.form for={%{}} id="upload-form" phx-change="validate_upload" phx-submit="save_upload">
        <.live_file_input upload={@uploads.photos} class="hidden" />
        <.live_file_input upload={@uploads.thumbs} class="hidden" />

        <.modal_body class="space-y-4">
          <div
            id="gallery-dropzone"
            phx-hook="GalleryUpload"
            phx-update="ignore"
            class="relative flex flex-col items-center justify-center gap-2 rounded-md border border-dashed border-base-300 px-4 py-10 text-center transition data-[dragging]:border-base-content data-[dragging]:bg-base-200"
          >
            <.icon name="hero-photo" class="size-8 text-base-content/50" />
            <p class="text-sm">
              <label for="gallery-picker" class="link font-medium">Choose photos</label>
              <span class="text-base-content/60">or drag them here</span>
            </p>
            <p class="text-xs text-base-content/50">JPEG, PNG or WebP, up to {@max} at a time</p>
            <p data-status class="hidden text-xs text-base-content/60"></p>
            <input
              id="gallery-picker"
              type="file"
              accept="image/jpeg,image/png,image/webp"
              multiple
              class="sr-only"
            />
          </div>

          <p :for={error <- Enum.uniq(@errors)} class="text-sm text-error">
            {error_to_string(error)}
          </p>

          <ul :if={@entries != []} id="upload-entries" class="grid grid-cols-3 gap-2 sm:grid-cols-5">
            <li
              :for={entry <- @entries}
              id={"entry-#{entry.ref}"}
              class="relative aspect-[4/3] overflow-hidden rounded-md bg-base-200"
            >
              <.live_img_preview entry={entry} class="size-full object-cover" />
              <div
                :if={!entry.done?}
                class="absolute inset-x-1.5 bottom-1.5 h-1 overflow-hidden rounded-full bg-black/40"
              >
                <div class="h-full bg-white" style={"width: #{entry.progress}%"}></div>
              </div>
              <button
                type="button"
                phx-click="cancel_entry"
                phx-value-ref={entry.ref}
                phx-value-name={entry.client_name}
                aria-label="Remove photo"
                class="absolute top-1 right-1 flex size-6 items-center justify-center rounded-full bg-black/60 text-white hover:bg-black/80"
              >
                <.icon name="hero-x-mark-mini" class="size-4" />
              </button>
            </li>
          </ul>
        </.modal_body>
        <.modal_footer>
          <.button type="button" class="btn btn-ghost" phx-click="close_modal">Cancel</.button>
          <.button
            id="save-upload"
            class="btn btn-primary"
            disabled={!@ready?}
            phx-disable-with="Adding..."
          >
            {add_label(length(@entries))}
          </.button>
        </.modal_footer>
      </.form>
    </.modal_frame>
    """
  end

  ## Lifecycle

  def mount(_params, _session, socket) do
    staff? = User.privileged?(socket.assigns.current_scope)
    if connected?(socket), do: Gallery.subscribe()

    socket =
      socket
      |> assign(:page_title, "Gallery")
      |> assign(:staff?, staff?)
      |> assign(:managing?, false)
      |> assign(:modal, nil)
      |> assign(:form, nil)
      |> assign(:selected, nil)
      |> assign(:max_photos, @max_photos)
      |> load_albums()

    socket =
      if staff? do
        socket
        |> allow_upload(:photos,
          accept: ~w(.jpg .jpeg),
          max_entries: @max_photos,
          max_file_size: 15_000_000,
          auto_upload: true
        )
        |> allow_upload(:thumbs,
          accept: ~w(.jpg .jpeg),
          max_entries: @max_photos,
          max_file_size: 2_000_000,
          auto_upload: true
        )
      else
        socket
      end

    {:ok, socket}
  end

  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :index, _params), do: assign(socket, :selected, nil)

  defp apply_action(socket, :show, %{"id" => id}) do
    with {photo_id, ""} <- Integer.parse(id),
         %{} = selected <- find_photo(socket.assigns.albums, photo_id) do
      assign(socket, :selected, selected)
    else
      _ ->
        socket
        |> put_flash(:error, "Photo not found.")
        |> push_patch(to: ~p"/gallery")
    end
  end

  def handle_info(:gallery_updated, socket) do
    socket = load_albums(socket)

    case socket.assigns.live_action do
      :show ->
        {:noreply,
         apply_action(socket, :show, %{
           "id" => to_string(socket.assigns.selected && socket.assigns.selected.image.id)
         })}

      _ ->
        {:noreply, socket}
    end
  end

  ## Staff events. Each one re-checks the role so a guest can't send them.

  def handle_event(event, _params, %{assigns: %{staff?: false}} = socket)
      when event != "close_modal" do
    {:noreply, put_flash(socket, :error, "You don't have permission to do that.")}
  end

  def handle_event("close_modal", _params, socket) do
    {:noreply, close_modal(socket)}
  end

  def handle_event("toggle_manage", _params, socket) do
    {:noreply, update(socket, :managing?, &(!&1))}
  end

  def handle_event("new_album", _params, socket) do
    {:noreply,
     socket
     |> assign(:modal, {:new_album})
     |> assign(:form, to_form(Gallery.change_album(%Album{})))}
  end

  def handle_event("edit_album", %{"id" => id}, socket) do
    album = Gallery.get_album!(id)

    {:noreply,
     socket
     |> assign(:modal, {:edit_album, album})
     |> assign(:form, to_form(Gallery.change_album(album)))}
  end

  def handle_event("validate_album", %{"album" => params}, socket) do
    album =
      case socket.assigns.modal do
        {:edit_album, album} -> album
        _ -> %Album{}
      end

    {:noreply,
     assign(socket, :form, to_form(Gallery.change_album(album, params), action: :validate))}
  end

  def handle_event("save_album", %{"album" => params}, socket) do
    {result, message} =
      case socket.assigns.modal do
        {:edit_album, album} -> {Gallery.update_album(album, params), "Album updated."}
        _ -> {Gallery.create_album(params), "Album created."}
      end

    case result do
      {:ok, _album} ->
        {:noreply, socket |> close_modal() |> load_albums() |> put_flash(:info, message)}

      {:error, changeset} ->
        {:noreply, assign(socket, :form, to_form(changeset))}
    end
  end

  def handle_event("move_album", %{"id" => id, "dir" => dir}, socket) do
    Gallery.move_album(Gallery.get_album!(id), direction(dir))
    {:noreply, load_albums(socket)}
  end

  def handle_event("delete_album", %{"id" => id}, socket) do
    {:ok, album} = Gallery.delete_album(Gallery.get_album!(id))
    {:noreply, socket |> load_albums() |> put_flash(:info, "Deleted “#{album.title}”.")}
  end

  def handle_event("edit_photo", %{"id" => id}, socket) do
    photo = Gallery.get_photo!(id)

    {:noreply,
     socket
     |> assign(:modal, {:edit_photo, photo})
     |> assign(:form, to_form(Gallery.change_photo(photo)))}
  end

  def handle_event("save_photo", %{"photo" => params}, socket) do
    {:edit_photo, photo} = socket.assigns.modal

    case Gallery.update_photo(photo, params) do
      {:ok, _} ->
        {:noreply, socket |> close_modal() |> load_albums() |> put_flash(:info, "Caption saved.")}

      {:error, changeset} ->
        {:noreply, assign(socket, :form, to_form(changeset))}
    end
  end

  def handle_event("move_photo", %{"id" => id, "dir" => dir}, socket) do
    Gallery.move_photo(Gallery.get_photo!(id), direction(dir))
    {:noreply, load_albums(socket)}
  end

  def handle_event("delete_photo", %{"id" => id}, socket) do
    {:ok, _} = Gallery.delete_photo(Gallery.get_photo!(id))
    {:noreply, socket |> load_albums() |> put_flash(:info, "Photo deleted.")}
  end

  def handle_event("open_upload", %{"id" => id}, socket) do
    {:noreply, assign(socket, :modal, {:upload, Gallery.get_album!(id)})}
  end

  def handle_event("validate_upload", _params, socket), do: {:noreply, socket}

  def handle_event("cancel_entry", %{"ref" => ref, "name" => name}, socket) do
    socket = cancel_upload(socket, :photos, ref)

    socket =
      case Enum.find(socket.assigns.uploads.thumbs.entries, &(&1.client_name == name)) do
        nil -> socket
        thumb -> cancel_upload(socket, :thumbs, thumb.ref)
      end

    {:noreply, socket}
  end

  def handle_event("save_upload", _params, socket) do
    {:upload, album} = socket.assigns.modal

    thumbs =
      socket
      |> consume_uploaded_entries(:thumbs, fn %{path: path}, entry ->
        {:ok, {entry.client_name, File.read!(path)}}
      end)
      |> Map.new()

    results =
      consume_uploaded_entries(socket, :photos, fn %{path: path}, entry ->
        full = File.read!(path)
        {:ok, Gallery.add_photo(album, full, Map.get(thumbs, entry.client_name, full))}
      end)

    added = Enum.count(results, &match?({:ok, _}, &1))
    failed = length(results) - added

    # The entries are consumed, so just hide the modal (cancelling them would fail).
    socket =
      socket
      |> assign(:modal, nil)
      |> load_albums()
      |> put_flash(:info, "Added #{photo_count(List.duplicate(nil, added))} to “#{album.title}”.")

    socket =
      if failed > 0,
        do: put_flash(socket, :error, "#{failed} couldn't be saved. Please try them again."),
        else: socket

    {:noreply, socket}
  end

  ## Helpers

  defp load_albums(socket) do
    albums = Gallery.list_albums()
    visible = if socket.assigns.staff?, do: albums, else: Enum.reject(albums, &(&1.photos == []))

    socket
    |> assign(:albums, albums)
    |> assign(:visible_albums, visible)
  end

  defp close_modal(socket) do
    socket =
      if socket.assigns[:uploads] && socket.assigns.uploads[:photos] do
        Enum.reduce([:photos, :thumbs], socket, fn name, acc ->
          Enum.reduce(acc.assigns.uploads[name].entries, acc, &cancel_upload(&2, name, &1.ref))
        end)
      else
        socket
      end

    socket |> assign(:modal, nil) |> assign(:form, nil)
  end

  defp find_photo(albums, photo_id) do
    Enum.find_value(albums, fn album ->
      images =
        album.photos
        |> Enum.with_index(1)
        |> Enum.map(fn {photo, i} -> image(album, photo, i) end)

      case Enum.find(images, &(&1.id == photo_id)) do
        nil -> nil
        image -> %{album: album, image: image, images: images}
      end
    end)
  end

  defp image(album, %Photo{} = photo, position) do
    %{
      id: photo.id,
      position: position,
      src: Gallery.photo_url(photo),
      thumb: Gallery.thumb_url(photo),
      alt: alt_text(album, photo, position),
      caption: photo.caption
    }
  end

  defp alt_text(_album, %Photo{caption: caption}, _i) when is_binary(caption), do: caption
  defp alt_text(album, _photo, i), do: "#{album.title}, photo #{i}"

  defp direction("up"), do: :up
  defp direction(_), do: :down

  defp photo_count([_]), do: "1 photo"
  defp photo_count(list), do: "#{length(list)} photos"

  defp add_label(0), do: "Add photos"
  defp add_label(1), do: "Add 1 photo"
  defp add_label(n), do: "Add #{n} photos"

  defp error_to_string(:too_large), do: "One of the photos is too large."
  defp error_to_string(:too_many_files), do: "Choose up to #{@max_photos} photos at a time."
  defp error_to_string(:not_accepted), do: "Only JPEG, PNG and WebP photos are supported."
  defp error_to_string(_), do: "Something went wrong with that upload."
end
