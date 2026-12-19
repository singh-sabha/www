defmodule SinghSabhaWeb.Components.Modals.ImportPoster do
  @moduledoc """
  Calendar modal for creating events from a poster: upload an image, wait for
  the assistant to extract events, then review, edit, accept or discard them.

  The parent LiveView owns the drafts (`:drafts`, `:draft`) and listens for the
  poster worker's PubSub messages; this component handles the upload and the
  review actions, then tells the parent to refresh with `{:draft_changed, id}`.
  """
  use SinghSabhaWeb, :live_component

  alias SinghSabha.{Drafts, Events}
  alias SinghSabha.Workers.Poster
  alias SinghSabhaWeb.Helpers.{Colour, EventType, Timezone}

  attr :id, :string, required: true
  attr :drafts, :list, required: true
  attr :draft, :map, default: nil
  attr :close_path, :string, required: true
  attr :back_path, :string, required: true
  attr :import_path, :any, required: true, doc: "fn draft_id, event_id -> path"

  @impl true
  def render(assigns) do
    ~H"""
    <div class="contents">
      <%= if @draft do %>
        <.modal_frame on_close={JS.patch(@close_path)}>
          <:header>
            <.link
              patch={@import_path.(nil, nil)}
              class="inline-flex items-center gap-1 text-xs font-medium text-base-content/60 hover:text-base-content"
            >
              <.icon name="hero-arrow-left" class="size-3" /> Import from a poster
            </.link>
            <h3 class="text-xl font-semibold leading-tight tracking-tight">Review events</h3>
            <p class="text-sm text-base-content/70">
              The assistant found {length(@draft.events)} {if length(@draft.events) == 1,
                do: "event",
                else: "events"}. Accept the ones you want on the calendar.
            </p>
          </:header>

          <.modal_body class="space-y-2">
            <div
              :for={event <- @draft.events}
              id={"draft-event-#{event.id}"}
              class="flex items-center gap-3 rounded-md border border-base-300 p-3 text-sm"
            >
              <div class="flex min-w-0 flex-1 flex-col gap-1">
                <p class="flex items-center gap-1.5 font-medium">
                  <span class={[
                    "size-2 shrink-0 rounded-full",
                    Colour.dot_colour(EventType.event_type_to_colour(event.event_type.display_name))
                  ]}>
                  </span>
                  <span class="truncate">{event.occasion}</span>
                </p>
                <p class="text-xs text-base-content/60">
                  {Timezone.datetime_range(event)} · {event.event_type.display_name}
                </p>
                <p :if={event.note not in [nil, ""]} class="truncate text-xs text-base-content/60">
                  {event.note}
                </p>
              </div>

              <div class="flex shrink-0 items-center gap-1">
                <.link
                  patch={@import_path.(@draft.id, event.id)}
                  class="btn btn-sm btn-ghost btn-square"
                  aria-label="Edit event"
                  title="Edit"
                >
                  <.icon name="hero-pencil-square" class="size-4" />
                </.link>
                <button
                  type="button"
                  class="btn btn-sm btn-ghost btn-square"
                  aria-label="Discard event"
                  title="Discard"
                  data-confirm="Discard this extracted event?"
                  phx-click="discard_event"
                  phx-value-event-id={event.id}
                  phx-target={@myself}
                >
                  <.icon name="hero-x-mark" class="size-4" />
                </button>
                <button
                  type="button"
                  class="btn btn-sm border-base-300"
                  phx-click="accept_event"
                  phx-value-event-id={event.id}
                  phx-target={@myself}
                >
                  <.icon name="hero-check" class="size-4" /> Accept
                </button>
              </div>
            </div>
          </.modal_body>

          <.modal_footer>
            <button
              type="button"
              class="btn btn-ghost mr-auto text-error"
              data-confirm="Delete this draft and all its events? This can't be undone."
              phx-click="delete_draft"
              phx-target={@myself}
            >
              <.icon name="hero-trash" class="size-4" /> Delete draft
            </button>
            <button
              type="button"
              class="btn btn-primary"
              phx-click="accept_all"
              phx-target={@myself}
              phx-disable-with="Adding..."
            >
              Accept all
            </button>
          </.modal_footer>
        </.modal_frame>
      <% else %>
        <.modal_frame on_close={JS.patch(@close_path)}>
          <:header>
            <.link
              patch={@back_path}
              class="inline-flex items-center gap-1 text-xs font-medium text-base-content/60 hover:text-base-content"
            >
              <.icon name="hero-arrow-left" class="size-3" /> Create Event
            </.link>
            <h3 class="text-xl font-semibold leading-tight tracking-tight">
              Import from a poster
            </h3>
            <p class="text-sm text-base-content/70">
              Upload a poster and the assistant will pull out its events for you to review.
            </p>
          </:header>

          <form
            id="upload-form"
            phx-change="validate"
            phx-submit="save"
            phx-target={@myself}
          >
            <.modal_body class="space-y-4">
              <div :if={@drafts != []} class="space-y-2">
                <p class="text-sm font-semibold">Waiting for review</p>
                <.link
                  :for={draft <- @drafts}
                  patch={@import_path.(draft.id, nil)}
                  class="flex items-center justify-between gap-3 rounded-md border border-base-300 p-3 text-sm transition-colors hover:border-base-content/25"
                >
                  <span class="flex min-w-0 items-center gap-2">
                    <.icon name="hero-photo" class="size-4 shrink-0 text-base-content/60" />
                    <span class="truncate">
                      Poster uploaded {Calendar.strftime(draft.inserted_at, "%b %-d, %-I:%M %p")}
                    </span>
                  </span>
                  <.icon name="hero-chevron-right" class="size-4 shrink-0 text-base-content/40" />
                </.link>
              </div>

              <%= if @uploaded_files != [] do %>
                <div class="space-y-2">
                  <div
                    :for={file <- @uploaded_files}
                    class="flex items-center gap-3 rounded-md border border-base-300 p-3 text-sm"
                  >
                    <.icon name="hero-photo" class="size-4 shrink-0 text-base-content/70" />
                    <div class="min-w-0 flex-1">
                      <p class="truncate font-medium">{file.filename}</p>
                      <p class="truncate text-xs text-base-content/60">
                        {if file.status == :processing,
                          do: "Reading your poster. This can take up to a minute.",
                          else: file.error || "Could not extract event details from image"}
                      </p>
                    </div>
                    <span
                      :if={file.status == :processing}
                      class="loading loading-spinner loading-xs shrink-0"
                    />
                    <.icon
                      :if={file.status == :error}
                      name="hero-exclamation-circle"
                      class="size-4 shrink-0 text-error"
                    />
                  </div>
                </div>
              <% else %>
                <label
                  phx-drop-target={@uploads.poster.ref}
                  class={[
                    @uploads.poster.entries != [] && "hidden",
                    "flex cursor-pointer flex-col items-center justify-center gap-1 rounded-md border border-dashed border-base-300 py-10 text-center transition-colors hover:border-base-content/25 hover:bg-base-200"
                  ]}
                >
                  <.icon name="hero-arrow-up-tray" class="mb-1 size-6 text-base-content/60" />
                  <span class="text-sm font-medium">Drop a poster here or click to browse</span>
                  <span class="text-xs text-base-content/50">PNG or JPG, up to 5 images</span>
                  <.live_file_input upload={@uploads.poster} class="hidden" />
                </label>

                <div
                  :for={entry <- @uploads.poster.entries}
                  class="flex items-center gap-3 rounded-md border border-base-300 p-3"
                >
                  <.icon name="hero-photo" class="size-5 shrink-0 text-base-content/70" />
                  <div class="min-w-0 flex-1">
                    <p class="truncate text-sm font-medium">{entry.client_name}</p>
                    <progress
                      class="progress progress-primary h-1.5 w-full"
                      value={entry.progress}
                      max="100"
                    />
                    <p
                      :for={err <- upload_errors(@uploads.poster, entry)}
                      class="mt-1 text-xs text-error"
                    >
                      {upload_error_message(err)}
                    </p>
                  </div>
                  <button
                    type="button"
                    phx-click="cancel_upload"
                    phx-value-ref={entry.ref}
                    phx-target={@myself}
                    class="btn btn-xs btn-ghost btn-circle shrink-0"
                    aria-label="Remove"
                  >
                    <.icon name="hero-x-mark" class="size-3" />
                  </button>
                </div>

                <p :for={err <- upload_errors(@uploads.poster)} class="text-xs text-error">
                  {upload_error_message(err)}
                </p>
              <% end %>
            </.modal_body>

            <.modal_footer>
              <%= if @uploaded_files != [] do %>
                <button
                  :if={Enum.all?(@uploaded_files, &(&1.status == :error))}
                  type="button"
                  class="btn"
                  phx-click="reset_uploads"
                  phx-target={@myself}
                >
                  Try again
                </button>
              <% else %>
                <.link patch={@back_path} class="btn btn-ghost">Cancel</.link>
                <button
                  type="submit"
                  class="btn btn-primary"
                  disabled={
                    @uploads.poster.entries == [] or
                      not Enum.all?(@uploads.poster.entries, & &1.done?) or
                      Enum.any?(
                        @uploads.poster.entries,
                        &(upload_errors(@uploads.poster, &1) != [])
                      )
                  }
                >
                  <.icon name="hero-sparkles" class="size-4" /> Extract events
                </button>
              <% end %>
            </.modal_footer>
          </form>
        </.modal_frame>
      <% end %>
    </div>
    """
  end

  @impl true
  def mount(socket) do
    {:ok,
     socket
     |> assign(:uploaded_files, [])
     |> allow_upload(:poster, accept: ~w(.png .jpg .jpeg), max_entries: 5, auto_upload: true)}
  end

  @impl true
  def update(%{poster_failed: {file_id, message}}, socket) do
    files =
      Enum.map(socket.assigns.uploaded_files, fn file ->
        if file.id == file_id, do: %{file | status: :error, error: message}, else: file
      end)

    {:ok, assign(socket, :uploaded_files, files)}
  end

  def update(assigns, socket) do
    {:ok, assign(socket, assigns)}
  end

  @impl true
  def handle_event("validate", _params, socket), do: {:noreply, socket}

  def handle_event("cancel_upload", %{"ref" => ref}, socket) do
    {:noreply, cancel_upload(socket, :poster, ref)}
  end

  def handle_event("reset_uploads", _params, socket) do
    {:noreply, assign(socket, :uploaded_files, [])}
  end

  def handle_event("save", _params, socket) do
    files =
      consume_uploaded_entries(socket, :poster, fn %{path: path}, entry ->
        key = "posters/#{entry.uuid}-#{entry.client_name}"
        file = %{id: entry.uuid, key: key, filename: entry.client_name}

        case "singh-sabha-posters"
             |> ExAws.S3.put_object(key, File.read!(path))
             |> ExAws.request() do
          {:ok, _} ->
            %{"id" => file.id, "key" => key, "filename" => entry.client_name}
            |> Poster.new()
            |> Oban.insert()

            {:ok, Map.merge(file, %{status: :processing, error: nil})}

          {:error, _reason} ->
            {:ok,
             Map.merge(file, %{
               status: :error,
               error: "Could not store this file. Please try again."
             })}
        end
      end)

    {:noreply, update(socket, :uploaded_files, &(&1 ++ files))}
  end

  def handle_event("accept_event", %{"event-id" => event_id}, socket) do
    with %{} = event <- find_event(socket, event_id),
         {:ok, _} <- Events.update_event(event, %{"draft_id" => nil}) do
      changed(socket)
    else
      _ -> flash(socket, :error, "Could not accept event.")
    end
  end

  def handle_event("accept_all", _params, socket) do
    Enum.each(socket.assigns.draft.events, &Events.update_event(&1, %{"draft_id" => nil}))
    changed(socket)
  end

  def handle_event("discard_event", %{"event-id" => event_id}, socket) do
    with %{} = event <- find_event(socket, event_id),
         {:ok, _} <- Events.delete_event(event) do
      changed(socket)
    else
      _ -> flash(socket, :error, "Could not discard event.")
    end
  end

  def handle_event("delete_draft", _params, socket) do
    case Drafts.delete_draft_and_events(socket.assigns.draft) do
      {:ok, _} -> changed(socket)
      {:error, _} -> flash(socket, :error, "Could not delete draft.")
    end
  end

  defp find_event(socket, event_id) do
    Enum.find(socket.assigns.draft.events, &(to_string(&1.id) == event_id))
  end

  defp changed(socket) do
    send(self(), {:draft_changed, socket.assigns.draft.id})
    {:noreply, socket}
  end

  defp flash(socket, kind, message) do
    send(self(), {:put_flash, kind, message})
    {:noreply, socket}
  end

  defp upload_error_message(:not_accepted), do: "Only PNG or JPG images are supported."
  defp upload_error_message(:too_large), do: "This file is too large."
  defp upload_error_message(:too_many_files), do: "You can upload up to 5 posters at a time."
  defp upload_error_message(err), do: Phoenix.Naming.humanize(err)
end
