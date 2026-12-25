defmodule SinghSabhaWeb.HomeLive.Sections.Hero do
  use Phoenix.Component
  use SinghSabhaWeb, :verified_routes

  import SinghSabhaWeb.CoreComponents

  alias Phoenix.LiveView.JS

  def section(assigns) do
    ~H"""
    <section
      class="relative bg-cover bg-center bg-no-repeat"
      style="background-image: url('/images/gurdwara.jpg')"
    >
      <div class="absolute inset-0 bg-black/50 backdrop-blur-md"></div>
      <div class="relative mx-auto min-h-[calc(100svh-4rem)] p-4 flex flex-col justify-center items-center">
        <div class="w-full max-w-4xl mx-auto text-center space-y-8">
          <p class="text-sm font-semibold uppercase tracking-widest text-white/70">
            Gurdwara Singh Sabha of Victoria
          </p>
          <figure class="space-y-6">
            <blockquote class="space-y-5">
              <h1 class="font-gurmukhi text-3xl font-semibold leading-[1.3] text-white sm:text-4xl md:text-5xl lg:text-6xl">
                ਆਵਹੁ ਸਿਖ ਸਤਿਗੁਰੂ ਕੇ ਪਿਆਰਿਹੋ ਗਾਵਹੁ ਸਚੀ ਬਾਣੀ ॥
              </h1>
              <p class="mx-auto max-w-2xl text-lg text-white/90 sm:text-2xl">
                "Come, O beloved Sikhs of the True Guru, and sing the True Word of His Bani."
              </p>
            </blockquote>
            <figcaption class="text-sm text-balance text-white/60">
              Guru Amar Das Ji · Anand Sahib · Guru Granth Sahib Ji, Ang 920
            </figcaption>
          </figure>
          <div class="flex flex-wrap justify-center gap-2">
            <.link
              phx-click={JS.dispatch("scroll-to-content", detail: %{target: "#services"})}
              class="btn btn-primary"
            >
              <.icon name="hero-hand-raised" class="size-5" /> Our services
            </.link>
            <.link
              phx-click={JS.dispatch("scroll-to-content", detail: %{target: "#donations"})}
              class="btn"
            >
              <.icon name="hero-currency-dollar" class="size-5" /> Donate
            </.link>
          </div>
        </div>
        <.button
          phx-click={JS.dispatch("scroll-to-content", detail: %{target: "#upcoming-events"})}
          class="absolute bottom-8 left-1/2 -translate-x-1/2 text-white hover:text-white/80 transition-colors focus:outline-none cursor-pointer animate-bounce"
          aria-label="Scroll to content"
        >
          <.icon name="hero-chevron-down" class="w-8 h-8" />
        </.button>
      </div>
    </section>
    """
  end
end
