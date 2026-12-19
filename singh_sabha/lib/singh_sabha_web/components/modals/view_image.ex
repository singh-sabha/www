defmodule SinghSabhaWeb.Components.Modals.ViewImage do
  use SinghSabhaWeb, :live_component

  attr :id, :string, required: true
  attr :image, :map, required: true
  attr :total, :integer, required: true

  def render(assigns) do
    ~H"""
    <div class="contents">
      <.modal_frame
        title="Construction and Growth"
        subtitle={"Photo #{@image.id} of #{@total}"}
        on_close={JS.patch(~p"/gallery")}
        size="lg"
      >
        <.modal_body>
          <img
            src={@image.src}
            alt={@image.alt}
            class="mx-auto block max-h-[65vh] max-w-full rounded-md object-contain"
          />
        </.modal_body>

        <.modal_footer :if={@total > 1}>
          <.link
            id="gallery-prev"
            patch={~p"/gallery/#{prev_id(@image.id, @total)}"}
            phx-window-keydown={JS.patch(~p"/gallery/#{prev_id(@image.id, @total)}")}
            phx-key="ArrowLeft"
            class="btn btn-sm mr-auto"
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
        </.modal_footer>
      </.modal_frame>
    </div>
    """
  end

  defp prev_id(id, total), do: if(id <= 1, do: total, else: id - 1)
  defp next_id(id, total), do: if(id >= total, do: 1, else: id + 1)

  def update(assigns, socket) do
    {:ok, assign(socket, assigns)}
  end
end
