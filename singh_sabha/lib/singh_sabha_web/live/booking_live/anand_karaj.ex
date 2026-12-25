defmodule SinghSabhaWeb.BookingLive.AnandKaraj do
  @moduledoc """
  Where an Anand Karaj family uploads their completed booking form and ID copies,
  reached from the booking's status page. Like the status page, the
  unguessable token in the URL is the access check.
  """
  use SinghSabhaWeb, :live_view

  alias SinghSabha.{AnandKaraj, Events}
  alias SinghSabha.Events.EventNotifier
  alias SinghSabhaWeb.AnandKarajUploads

  @impl true
  def render(assigns) do
    ~H"""
    <div class="mx-auto max-w-3xl space-y-8">
      <div class="space-y-1">
        <.link
          navigate={~p"/bookings/#{@event.status_token}"}
          class="inline-flex items-center gap-1 text-sm text-base-content/60 hover:text-base-content"
        >
          <.icon name="hero-arrow-left" class="size-4" /> Back to booking
        </.link>
        <h1 class="text-3xl font-semibold tracking-tight">Anand Karaj booking form</h1>
        <p class="text-sm text-base-content/60">{@event.occasion} · {when_label(@event)}</p>
      </div>

      <figure :if={@note} id="changes-note" role="alert" class="rounded-lg border border-base-300">
        <figcaption class="flex items-center gap-2 border-b border-base-300 px-4 py-3 text-sm font-medium">
          <.icon name="hero-arrow-path" class="size-4 text-yellow-600 dark:text-yellow-500" />
          The Gurdwara asked for a new copy
        </figcaption>
        <blockquote class="space-y-1 px-4 py-3 text-sm text-base-content/80">
          <p :for={line <- String.split(@note, ~r/\R+/, trim: true)}>{line}</p>
        </blockquote>
      </figure>

      <.form for={@form} id="anand-karaj-form" phx-change="validate" phx-submit="submit">
        <div class="space-y-8">
          <.step number={1} title="Fill in the form">
            <p class="text-sm text-base-content/70">
              Download the booking form and read the guidelines with your family. Fill it in with the
              names and phone numbers of the bride, the groom and one parent or guardian from each
              family. You can print it, or fill it in in a PDF app on your phone or computer.
            </p>
            <a
              id="download-form"
              href={AnandKaraj.pdf_path()}
              target="_blank"
              rel="noopener"
              class="btn border-base-300"
            >
              <.icon name="hero-arrow-down-tray" class="size-4" /> Download the booking form
            </a>
          </.step>

          <.step number={2} title="Upload it with your IDs">
            <p class="text-sm text-base-content/70">
              Only Gurdwara staff can see these files.
            </p>
            <AnandKarajUploads.fields uploads={@uploads} errors={@errors} />
          </.step>

          <div class="flex flex-col gap-3 border-t border-base-300 pt-6 sm:flex-row sm:items-center sm:justify-between">
            <p class="text-xs text-base-content/60">
              Staff will check your form, then you can pay the deposit.
            </p>
            <.button id="submit-anand-karaj" phx-disable-with="Sending..." class="btn btn-primary">
              Send for review
            </.button>
          </div>
        </div>
      </.form>
    </div>
    """
  end

  attr :number, :integer, required: true
  attr :title, :string, required: true
  slot :inner_block, required: true

  defp step(assigns) do
    ~H"""
    <section class="space-y-4 rounded-lg border border-base-300 p-4 sm:p-6">
      <h2 class="flex items-center gap-3 text-lg font-semibold">
        <span class="flex size-7 shrink-0 items-center justify-center rounded-full bg-base-content text-sm text-base-100">
          {@number}
        </span>
        {@title}
      </h2>
      {render_slot(@inner_block)}
    </section>
    """
  end

  @impl true
  def mount(%{"token" => token}, _session, socket) do
    event = Events.get_event_by_status_token(token)

    if event && AnandKaraj.stage(event) == :upload do
      form = AnandKaraj.form(event)
      if connected?(socket), do: Phoenix.PubSub.subscribe(SinghSabha.PubSub, "events")

      {:ok,
       socket
       |> assign(
         page_title: "Anand Karaj booking form",
         event: event,
         note: form && form.changes_note,
         form: to_form(%{}, as: :upload),
         errors: %{}
       )
       |> AnandKarajUploads.allow()}
    else
      to = if event, do: ~p"/bookings/#{token}", else: ~p"/"
      {:ok, push_navigate(socket, to: to)}
    end
  end

  # If staff attach paper copies (or the booking changes) while the family is
  # here, send them to the status page instead of letting them upload again.
  @impl true
  def handle_info({msg, %{id: id}}, %{assigns: %{event: %{id: id}}} = socket)
      when msg in [:event_updated, :event_deleted] do
    event = Events.get_event_by_status_token(socket.assigns.event.status_token)

    cond do
      is_nil(event) ->
        {:noreply, push_navigate(socket, to: ~p"/")}

      AnandKaraj.stage(event) != :upload ->
        {:noreply, push_navigate(socket, to: ~p"/bookings/#{event.status_token}")}

      true ->
        form = AnandKaraj.form(event)
        {:noreply, assign(socket, event: event, note: form && form.changes_note)}
    end
  end

  def handle_info(_message, socket), do: {:noreply, socket}

  @impl true
  def handle_event("validate", _params, socket) do
    # Clear the message for anything that's now been added.
    errors = Map.take(socket.assigns.errors, Map.keys(AnandKarajUploads.missing(socket)))
    {:noreply, assign(socket, :errors, errors)}
  end

  def handle_event("cancel_upload", %{"name" => name, "ref" => ref}, socket)
      when name in ~w(signed_form bride_id groom_id) do
    {:noreply, cancel_upload(socket, String.to_existing_atom(name), ref)}
  end

  def handle_event("submit", _params, socket) do
    event = socket.assigns.event

    case AnandKarajUploads.missing(socket) do
      missing when missing != %{} ->
        {:noreply,
         socket
         |> assign(:errors, missing)
         |> put_flash(:error, "Please add the highlighted files and send again.")
         |> push_event("scroll-to-error", %{})}

      _ ->
        case AnandKaraj.upload(event, AnandKarajUploads.consume(socket)) do
          {:ok, _form} ->
            updated = Events.get_event_by_status_token(event.status_token)
            Phoenix.PubSub.broadcast(SinghSabha.PubSub, "events", {:event_updated, updated})
            EventNotifier.anand_karaj_form_submitted(updated)

            {:noreply,
             socket
             |> put_flash(:success, "Thank you! The Gurdwara will check your form shortly.")
             |> push_navigate(to: ~p"/bookings/#{event.status_token}")}

          {:error, _} ->
            {:noreply,
             put_flash(socket, :error, "We couldn't save your files. Please try again.")}
        end
    end
  end

  defp when_label(%{start: %DateTime{} = start}) do
    local = SinghSabhaWeb.Helpers.Timezone.utc_to_local(start)
    Calendar.strftime(local, "%A, %B %-d, %Y at %-I:%M %p")
  end

  defp when_label(event), do: Calendar.strftime(event.requested, "%A, %B %-d, %Y")
end
