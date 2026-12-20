defmodule SinghSabhaWeb.Components.Modals.ViewImage do
  @moduledoc """
  Full-screen photo viewer for the gallery: large image on a dark stage, previous /
  next controls (buttons, arrow keys and swipe) and a thumbnail strip.
  """
  use SinghSabhaWeb, :live_component

  attr :id, :string, required: true
  attr :image, :map, required: true
  attr :images, :list, required: true
  attr :album, :string, required: true

  def render(assigns) do
    total = length(assigns.images)

    assigns =
      assign(assigns,
        total: total,
        prev: neighbour(assigns.images, assigns.image.id, -1),
        next: neighbour(assigns.images, assigns.image.id, 1)
      )

    ~H"""
    <div
      id="lightbox"
      role="dialog"
      aria-modal="true"
      aria-label={"#{@album}, photo #{@image.position} of #{@total}"}
      class="fixed inset-0 z-[100] flex flex-col bg-neutral-950 text-white"
    >
      <div class="flex items-center gap-3 px-4 py-3 sm:px-6">
        <div class="min-w-0 flex-1">
          <p class="truncate text-sm font-medium">{@album}</p>
          <p class="truncate text-xs text-white/60">
            <span class="tabular-nums">{@image.position} / {@total}</span>
            <span :if={@image.caption}>{" · " <> @image.caption}</span>
          </p>
        </div>
        <a
          href={@image.src}
          target="_blank"
          rel="noopener"
          class="btn btn-ghost btn-sm btn-circle text-white hover:bg-white/10"
          aria-label="Open full size"
          title="Open full size"
        >
          <.icon name="hero-arrow-top-right-on-square" class="size-5" />
        </a>
        <.link
          patch={~p"/gallery"}
          class="btn btn-ghost btn-sm btn-circle text-white hover:bg-white/10"
          aria-label="Close"
          title="Close (Esc)"
        >
          <.icon name="hero-x-mark" class="size-6" />
        </.link>
      </div>

      <div
        id="lightbox-stage"
        phx-hook="Lightbox"
        class="relative flex min-h-0 flex-1 items-center justify-center px-2 sm:px-20"
      >
        <img
          id={"lightbox-image-#{@image.id}"}
          src={@image.src}
          alt={@image.alt}
          class="max-h-full max-w-full rounded-sm object-contain shadow-2xl select-none"
          draggable="false"
        />

        <.link
          :if={@total > 1}
          id="gallery-prev"
          patch={~p"/gallery/#{@prev.id}"}
          phx-window-keydown={JS.patch(~p"/gallery/#{@prev.id}")}
          phx-key="ArrowLeft"
          class="btn btn-circle absolute left-2 top-1/2 hidden -translate-y-1/2 border-white/15 bg-white/10 text-white hover:bg-white/20 sm:inline-flex sm:left-4"
          aria-label="Previous photo"
          title="Previous (←)"
        >
          <.icon name="hero-chevron-left" class="size-5" />
        </.link>
        <.link
          :if={@total > 1}
          id="gallery-next"
          patch={~p"/gallery/#{@next.id}"}
          phx-window-keydown={JS.patch(~p"/gallery/#{@next.id}")}
          phx-key="ArrowRight"
          class="btn btn-circle absolute right-2 top-1/2 hidden -translate-y-1/2 border-white/15 bg-white/10 text-white hover:bg-white/20 sm:inline-flex sm:right-4"
          aria-label="Next photo"
          title="Next (→)"
        >
          <.icon name="hero-chevron-right" class="size-5" />
        </.link>

        <%!-- Warm the cache so stepping through feels instant. --%>
        <img :if={@total > 1} src={@next.src} alt="" class="hidden" aria-hidden="true" />
        <img :if={@total > 2} src={@prev.src} alt="" class="hidden" aria-hidden="true" />
      </div>

      <div :if={@total > 1} class="flex items-center justify-center gap-6 pt-3 sm:hidden">
        <.link
          patch={~p"/gallery/#{@prev.id}"}
          class="btn btn-circle border-white/15 bg-white/10 text-white"
          aria-label="Previous photo"
        >
          <.icon name="hero-chevron-left" class="size-5" />
        </.link>
        <span class="text-xs text-white/60">Swipe to browse</span>
        <.link
          patch={~p"/gallery/#{@next.id}"}
          class="btn btn-circle border-white/15 bg-white/10 text-white"
          aria-label="Next photo"
        >
          <.icon name="hero-chevron-right" class="size-5" />
        </.link>
      </div>

      <div
        :if={@total > 1}
        id="lightbox-strip"
        class="relative flex gap-1.5 overflow-x-auto px-4 py-3 [scrollbar-width:none] sm:justify-center-safe sm:px-6"
      >
        <.link
          :for={thumb <- @images}
          id={"thumb-#{thumb.id}"}
          patch={~p"/gallery/#{thumb.id}"}
          data-active={to_string(thumb.id == @image.id)}
          aria-current={thumb.id == @image.id && "true"}
          aria-label={"Photo #{thumb.position}"}
          class={[
            "block h-12 w-16 shrink-0 overflow-hidden rounded-sm transition sm:h-14 sm:w-20",
            if(thumb.id == @image.id,
              do: "opacity-100 ring-2 ring-white",
              else: "opacity-40 hover:opacity-80"
            )
          ]}
        >
          <img src={thumb.thumb} alt="" loading="lazy" class="size-full object-cover" />
        </.link>
      </div>
    </div>
    """
  end

  defp neighbour(images, id, step) do
    index = Enum.find_index(images, &(&1.id == id)) || 0
    Enum.at(images, rem(index + step + length(images), length(images)))
  end

  def update(assigns, socket) do
    {:ok, assign(socket, assigns)}
  end
end
