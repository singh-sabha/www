defmodule SinghSabhaWeb.AnandKarajUploads do
  @moduledoc """
  Upload fields for the signed Anand Karaj form and the couple's ID copies,
  shared by the family's page and the staff page (for paper copies).

  A LiveView using these calls `allow/1` in mount, renders `fields/1` inside
  a form with `phx-change`, and handles `"cancel_upload"`.
  """
  use SinghSabhaWeb, :html

  @types ~w(.pdf .jpg .jpeg .png)
  @uploads [
    {:signed_form, "Signed booking form", "Upload the signed booking form"},
    {:bride_id, "Bride's ID", "Upload a copy of the bride's ID"},
    {:groom_id, "Groom's ID", "Upload a copy of the groom's ID"}
  ]

  @doc "Sets up the three uploads."
  def allow(socket) do
    socket
    |> Phoenix.LiveView.allow_upload(:signed_form,
      accept: @types,
      max_entries: 6,
      max_file_size: 15_000_000
    )
    |> Phoenix.LiveView.allow_upload(:bride_id,
      accept: @types,
      max_entries: 1,
      max_file_size: 10_000_000
    )
    |> Phoenix.LiveView.allow_upload(:groom_id,
      accept: @types,
      max_entries: 1,
      max_file_size: 10_000_000
    )
  end

  @doc "A message for each upload that's still missing or unfinished."
  def missing(socket) do
    for {name, _label, message} <- @uploads,
        entries = socket.assigns.uploads[name].entries,
        entries == [] or not Enum.all?(entries, & &1.done?) or
          Phoenix.Component.upload_errors(socket.assigns.uploads[name]) != [],
        into: %{},
        do: {name, message}
  end

  @doc "Reads the finished uploads into memory, ready for `AnandKaraj.upload/3`."
  def consume(socket) do
    read = fn name ->
      Phoenix.LiveView.consume_uploaded_entries(socket, name, fn %{path: path}, entry ->
        {:ok,
         {File.read!(path), entry.client_type,
          entry.client_name |> Path.extname() |> String.downcase()}}
      end)
    end

    %{form: read.(:signed_form), bride: hd(read.(:bride_id)), groom: hd(read.(:groom_id))}
  end

  attr :uploads, :map, required: true
  attr :errors, :map, default: %{}

  @doc "The signed form drop zone, then the two ID drop zones side by side."
  def fields(assigns) do
    ~H"""
    <div class="space-y-5">
      <.zone
        upload={@uploads.signed_form}
        label="Signed booking form"
        hint="The PDF, or a photo of each page (up to 6)"
        icon="hero-document-text"
        error={@errors[:signed_form]}
      />
      <div class="grid gap-5 sm:grid-cols-2">
        <.zone
          upload={@uploads.bride_id}
          label="Bride's ID"
          hint="Government-issued photo ID"
          icon="hero-identification"
          error={@errors[:bride_id]}
        />
        <.zone
          upload={@uploads.groom_id}
          label="Groom's ID"
          hint="Government-issued photo ID"
          icon="hero-identification"
          error={@errors[:groom_id]}
        />
      </div>
    </div>
    """
  end

  attr :upload, :any, required: true
  attr :label, :string, required: true
  attr :hint, :string, required: true
  attr :icon, :string, required: true
  attr :error, :string, default: nil

  defp zone(assigns) do
    assigns =
      assign(
        assigns,
        :messages,
        Enum.uniq(
          List.wrap(assigns.error) ++
            Enum.map(upload_errors(assigns.upload), &upload_error/1) ++
            Enum.flat_map(assigns.upload.entries, fn entry ->
              Enum.map(upload_errors(assigns.upload, entry), &upload_error/1)
            end)
        )
      )

    ~H"""
    <div id={"upload-#{@upload.name}"} class="space-y-2" data-field-error={@messages != [] || nil}>
      <span class="text-sm font-medium">{@label}</span>
      <ul :if={@upload.entries != []} class="space-y-2">
        <li
          :for={entry <- @upload.entries}
          class="flex items-center gap-3 rounded-md border border-base-300 p-2"
        >
          <.live_img_preview
            :if={entry.client_type in ["image/jpeg", "image/png"]}
            entry={entry}
            class="size-12 shrink-0 rounded object-cover"
          />
          <div
            :if={entry.client_type not in ["image/jpeg", "image/png"]}
            class="flex size-12 shrink-0 items-center justify-center rounded bg-base-200"
          >
            <.icon name="hero-document" class="size-6 text-base-content/50" />
          </div>
          <div class="min-w-0 flex-1 space-y-1">
            <p class="truncate text-sm">{entry.client_name}</p>
            <progress
              :if={entry.progress < 100}
              class="progress h-1 w-full"
              value={entry.progress}
              max="100"
            >
            </progress>
            <p :if={entry.progress == 100} class="text-xs text-base-content/60">
              {format_size(entry.client_size)}
            </p>
          </div>
          <button
            type="button"
            phx-click="cancel_upload"
            phx-value-name={@upload.name}
            phx-value-ref={entry.ref}
            class="btn btn-ghost btn-sm btn-square"
            aria-label={"Remove #{entry.client_name}"}
          >
            <.icon name="hero-x-mark" class="size-4" />
          </button>
        </li>
      </ul>
      <%!-- Kept outside the drop zone, which hides when full: removing the
           input would cancel an upload in progress. --%>
      <.live_file_input upload={@upload} class="sr-only" />
      <label
        :if={length(@upload.entries) < @upload.max_entries}
        for={@upload.ref}
        phx-drop-target={@upload.ref}
        class={[
          "flex cursor-pointer flex-col items-center justify-center gap-1.5 rounded-md border border-dashed p-5 text-center transition-colors hover:bg-base-200",
          if(@messages != [], do: "border-error", else: "border-base-300")
        ]}
      >
        <.icon name={@icon} class="size-7 text-base-content/40" />
        <span class="text-sm sm:hidden">
          {if @upload.entries == [], do: "Take a photo or choose a file", else: "Add another page"}
        </span>
        <span class="hidden text-sm sm:inline">
          {if @upload.entries == [], do: "Choose a file or drop it here", else: "Add another page"}
        </span>
        <span class="text-xs text-base-content/60">{@hint} · PDF, JPG or PNG</span>
      </label>
      <p :for={msg <- @messages} class="flex items-center gap-2 text-sm text-error">
        <.icon name="hero-exclamation-circle" class="size-4 shrink-0" /> {msg}
      </p>
    </div>
    """
  end

  defp format_size(bytes) when bytes >= 1_000_000, do: "#{Float.round(bytes / 1_000_000, 1)} MB"
  defp format_size(bytes), do: "#{max(div(bytes, 1000), 1)} KB"

  defp upload_error(:too_large), do: "That file is too large."
  defp upload_error(:not_accepted), do: "Upload a PDF, JPG or PNG."
  defp upload_error(:too_many_files), do: "That's too many files."
  defp upload_error(_), do: "That file couldn't be uploaded."
end
