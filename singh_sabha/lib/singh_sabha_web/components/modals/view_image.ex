defmodule SinghSabhaWeb.Components.Modals.ViewImage do
  use SinghSabhaWeb, :live_component

  attr :id, :string, required: true
  attr :image, :map, required: true
  attr :total, :integer, required: true

  def render(assigns) do
    ~H"""
    <div class="modal-box max-w-4xl">
      <.button
        type="button"
        class="btn btn-sm btn-circle btn-ghost absolute right-2 top-2"
        phx-click={JS.patch(~p"/gallery")}
      >
        <.icon name="hero-x-mark" class="size-4" />
      </.button>

      <h3 class="font-bold text-lg">Construction and Growth</h3>
      <p class="text-sm text-base-content/70 tabular-nums">
        Photo {@image.id} of {@total}
      </p>
      <img
        src={@image.src}
        alt={@image.alt}
        class="mt-4 mx-auto block max-h-[70vh] max-w-full rounded-md object-contain"
      />

      <div :if={@total > 1} class="mt-4 flex items-center justify-between">
        <.link
          id="gallery-prev"
          patch={~p"/gallery/#{prev_id(@image.id, @total)}"}
          phx-window-keydown={JS.patch(~p"/gallery/#{prev_id(@image.id, @total)}")}
          phx-key="ArrowLeft"
          class="btn btn-sm"
          aria-label="Previous photo"
        >
          <.icon name="hero-chevron-left" class="size-4" /> Previous
        </.link>
        <.link
          id="gallery-next"
          patch={~p"/gallery/#{next_id(@image.id, @total)}"}
          phx-window-keydown={JS.patch(~p"/gallery/#{next_id(@image.id, @total)}")}
          phx-key="ArrowRight"
          class="btn btn-sm"
          aria-label="Next photo"
        >
          Next <.icon name="hero-chevron-right" class="size-4" />
        </.link>
      </div>
    </div>
    """
  end

  defp prev_id(id, total), do: if(id <= 1, do: total, else: id - 1)
  defp next_id(id, total), do: if(id >= total, do: 1, else: id + 1)

  def update(assigns, socket) do
    {:ok, assign(socket, assigns)}
  end
end
