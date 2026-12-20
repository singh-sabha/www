defmodule SinghSabhaWeb.GalleryLive.Index do
  use SinghSabhaWeb, :live_view
  use SinghSabhaWeb, :html

  alias SinghSabhaWeb.Components.Modals.ViewImage
  alias SinghSabhaWeb.Helpers.Colour

  # TODO: use S3
  @images "priv/static/images/construction/gurdwara_construction_*.jpeg"
          |> Path.wildcard()
          |> Enum.sort()
          |> Enum.with_index(1)
          |> Enum.map(fn {path, i} ->
            %{
              id: i,
              src: "/images/construction/#{Path.basename(path)}",
              alt: "Gurdwara construction photo #{i}"
            }
          end)

  def render(assigns) do
    ~H"""
    <div class="space-y-8">
      <div class="space-y-1">
        <h1 class="text-3xl font-semibold tracking-tight">Gallery</h1>
        <p class="text-sm text-base-content/60">
          Moments from the life of our Gurdwara and sangat.
        </p>
      </div>

      <section class="space-y-4" aria-labelledby="album-construction">
        <div class="flex flex-col gap-2 rounded-md border border-base-300 p-4">
          <div class="flex items-center gap-2">
            <h2 id="album-construction" class="text-lg font-semibold tracking-tight">
              Construction and Growth
            </h2>
            <span class={["badge badge-sm tabular-nums", Colour.neutral_colour()]}>
              {length(@images)} photos
            </span>
          </div>
          <p class="text-sm text-base-content/70">
            A visual journey through the building of our Gurdwara: from the earliest foundations
            to the spaces where our sangat gathers today.
          </p>
        </div>

        <div id="gallery-grid" class="grid grid-cols-2 gap-2 sm:grid-cols-3 lg:grid-cols-4">
          <.link
            :for={image <- @images}
            id={"photo-#{image.id}"}
            patch={~p"/gallery/#{image.id}"}
            class="group relative block aspect-[4/3] overflow-hidden rounded-md bg-base-200"
            aria-label={"Open photo #{image.id} of #{length(@images)}"}
          >
            <img
              src={image.src}
              alt={image.alt}
              loading="lazy"
              decoding="async"
              class="size-full scale-[1.08] object-cover transition-transform duration-300 group-hover:scale-[1.14]"
              onerror="this.closest('a').style.display='none'"
            />
            <span class="pointer-events-none absolute inset-0 bg-black/0 transition-colors group-hover:bg-black/20">
            </span>
            <span class="pointer-events-none absolute right-2 bottom-2 flex size-8 items-center justify-center rounded-full bg-black/50 text-white opacity-0 transition-opacity group-hover:opacity-100">
              <.icon name="hero-arrows-pointing-out" class="size-4" />
            </span>
          </.link>
        </div>
      </section>

      <div
        :if={@live_action == :show}
        id="lightbox-container"
        phx-window-keydown={JS.patch(~p"/gallery")}
        phx-key="escape"
        phx-mounted={JS.add_class("overflow-hidden", to: "body")}
        phx-remove={JS.remove_class("overflow-hidden", to: "body")}
      >
        <.live_component
          module={ViewImage}
          id="view_image_modal"
          image={@selected_image}
          images={@images}
          album="Construction and Growth"
        />
      </div>
    </div>
    """
  end

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Gallery")
     |> assign(:images, @images)}
  end

  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :index, _params) do
    assign(socket, :selected_event, nil)
  end

  defp apply_action(socket, :show, %{"id" => id}) do
    case Integer.parse(id) do
      {int_id, ""} ->
        case Enum.find(socket.assigns.images, &(&1.id == int_id)) do
          nil ->
            socket
            |> put_flash(:error, "Image not found.")
            |> push_patch(to: ~p"/gallery")

          image ->
            assign(socket, :selected_image, image)
        end

      :error ->
        socket
        |> put_flash(:error, "Image not found.")
        |> push_patch(to: ~p"/gallery")
    end
  end
end
