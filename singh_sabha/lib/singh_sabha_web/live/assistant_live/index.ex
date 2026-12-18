defmodule SinghSabhaWeb.AssistantLive.Index do
  use SinghSabhaWeb, :live_view

  alias SinghSabhaWeb.Helpers.Colour
  alias SinghSabha.Drafts
  alias SinghSabha.Workers.Poster

  @impl true
  def mount(_, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(SinghSabha.PubSub, "drafts")
    end

    {:ok,
     socket
     |> assign(:drafts, Drafts.list_drafts())
     |> assign(:selected_event, nil)
     |> assign(:selected_event_ids, %{})
     |> assign(:open_file_id, nil)
     |> assign(:uploaded_files, [])
     |> assign(:processing?, false)
     |> allow_upload(:poster,
       accept: ~w(.png .jpg .jpeg),
       max_entries: 5,
       auto_upload: true
     )}
  end

  @impl true
  def handle_event("validate", _params, socket) do
    {:noreply, socket}
  end

  def handle_event("cancel_upload", %{"ref" => ref}, socket) do
    {:noreply, cancel_upload(socket, :poster, ref)}
  end

  def handle_event("reset_uploads", _params, socket) do
    {:noreply, socket |> assign(:uploaded_files, []) |> assign(:processing?, false)}
  end

  def handle_event("save", _params, socket) do
    if Enum.all?(socket.assigns.uploads.poster.entries, & &1.done?) do
      entries =
        consume_uploaded_entries(socket, :poster, fn %{path: path}, entry ->
          key = "posters/#{entry.uuid}-#{entry.client_name}"
          body = File.read!(path)

          case "singh-sabha-posters" |> ExAws.S3.put_object(key, body) |> ExAws.request() do
            {:ok, _} ->
              file = %{id: entry.uuid, key: key, filename: entry.client_name}

              %{"id" => file.id, "key" => file.key, "filename" => entry.client_name}
              |> Poster.new()
              |> Oban.insert()

              {:ok, Map.merge(file, %{status: :processing, error: nil})}

            {:error, _reason} ->
              {:ok,
               %{
                 id: entry.uuid,
                 key: key,
                 filename: entry.client_name,
                 status: :error,
                 error: "Could not store this file. Please try again."
               }}
          end
        end)

      files = entries

      {:noreply,
       socket
       |> update(:uploaded_files, &(&1 ++ files))
       |> assign(:processing?, true)}
    else
      {:noreply, put_flash(socket, :error, "Please wait for the upload to finish.")}
    end
  end

  @impl true
  def handle_info({:draft_created, draft_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/assistant/#{draft_id}/edit")}
  end

  def handle_info({:poster_failed, id, message}, socket) do
    files =
      Enum.map(socket.assigns.uploaded_files, fn file ->
        if file.id == id, do: %{file | status: :error, error: message}, else: file
      end)

    {:noreply, assign(socket, :uploaded_files, files)}
  end

  defp upload_error_message(:not_accepted), do: "Only PNG or JPG images are supported."
  defp upload_error_message(:too_large), do: "This file is too large."
  defp upload_error_message(:too_many_files), do: "You can upload up to 5 posters at a time."
  defp upload_error_message(err), do: Phoenix.Naming.humanize(err)
end
