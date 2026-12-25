defmodule SinghSabhaWeb.HomeLive.Sections.Donations do
  use Phoenix.Component
  use SinghSabhaWeb, :html

  @email "singhsabhayyj@gmail.com"
  @stripe_url "https://donate.stripe.com/eVa5m4deM9G99QkbIJ"

  def section(assigns) do
    assigns =
      assigns
      |> assign(:email, @email)
      |> assign(:stripe_url, @stripe_url)

    ~H"""
    <section id="donations" class="overflow-hidden rounded-lg border border-base-300">
      <div class="grid md:grid-cols-5">
        <%!-- Bookends the hero: a line of Gurbani, here on sharing what you earn. --%>
        <figure class="flex flex-col justify-center gap-5 bg-base-200 px-6 py-10 sm:px-10 md:col-span-3 md:py-14">
          <p class="text-xs font-semibold uppercase tracking-widest text-base-content/50">
            Dasvandh
          </p>
          <blockquote class="space-y-4">
            <p class="font-gurmukhi text-2xl leading-relaxed sm:text-3xl">
              ਘਾਲਿ ਖਾਇ ਕਿਛੁ ਹਥਹੁ ਦੇਇ ॥<br />ਨਾਨਕ ਰਾਹੁ ਪਛਾਣਹਿ ਸੇਇ ॥
            </p>
            <p class="max-w-md text-base-content/70">
              "One who works for what he eats, and gives some of what he has - O Nanak, he knows the Path."
            </p>
          </blockquote>
          <figcaption class="text-sm text-base-content/50">
            Guru Nanak Dev Ji · Sarang Ki Vaar · Guru Granth Sahib Ji, Ang 1245
          </figcaption>
        </figure>

        <div class="flex flex-col gap-6 px-6 py-10 sm:px-10 md:col-span-2 md:py-14">
          <div class="space-y-2">
            <h2 class="text-2xl font-semibold tracking-tight">Support our mission</h2>
            <p class="text-sm text-base-content/70">
              Your seva keeps Langar served, the Gurdwara open and our programmes running.
            </p>
          </div>

          <a
            id="donate-online"
            href={@stripe_url}
            target="_blank"
            rel="noopener noreferrer"
            class="btn btn-primary w-full"
          >
            Donate online
          </a>

          <div class="flex items-center gap-3 text-xs text-base-content/50">
            <span class="h-px flex-1 bg-base-300"></span>
            or by e-Transfer <span class="h-px flex-1 bg-base-300"></span>
          </div>

          <div id="donate-etransfer" class="space-y-1.5">
            <div class="flex items-center justify-between gap-2 rounded-md border border-base-300 py-1.5 pl-3 pr-1.5">
              <span class="truncate text-sm font-medium">{@email}</span>
              <button
                type="button"
                class="btn btn-ghost btn-square btn-sm"
                aria-label="Copy email address"
                phx-click={JS.dispatch("phx:copy", detail: %{text: @email})}
              >
                <.icon name="hero-clipboard" class="size-4 [[data-copied]_&]:hidden" />
                <.icon name="hero-check" class="size-4 hidden [[data-copied]_&]:block" />
              </button>
            </div>
            <p class="text-xs text-base-content/50">
              Autodeposit is on, no security question needed.
            </p>
          </div>

          <p class="mt-auto border-t border-base-300 pt-4 text-xs text-base-content/60">
            We're a registered charity. For an official tax receipt, email <a
              href={"mailto:#{@email}?subject=Tax%20receipt"}
              class="link"
            >{@email}</a>.
          </p>
        </div>
      </div>
    </section>
    """
  end
end
