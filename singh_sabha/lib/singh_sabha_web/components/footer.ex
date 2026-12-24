defmodule SinghSabhaWeb.Components.Footer do
  use Phoenix.Component
  use SinghSabhaWeb, :verified_routes

  import SinghSabhaWeb.CoreComponents

  @socials [
    {"youtube", "YouTube", "https://www.youtube.com/@GurdwaraSinghSabhaVictoria"},
    {"facebook", "Facebook", "https://www.facebook.com/SinghSabhaYYJ"},
    {"whatsapp", "WhatsApp", "https://chat.whatsapp.com/EHUVUDyJ2AT9ftM3k48BBN"},
    {"github", "GitHub", "https://github.com/singh-sabha"}
  ]

  def footer(assigns) do
    assigns = assign(assigns, :socials, @socials)

    ~H"""
    <footer class="footer sm:footer-horizontal bg-base-200 text-base-content p-10 border-t border-base-300">
      <nav>
        <h6 class="footer-title">Services</h6>
        <.link navigate={~p"/calendar"} class="link link-hover py-1">Calendar</.link>
        <.link navigate={~p"/calendar/new"} class="link link-hover py-1">Book an event</.link>
        <a
          href={feed_url()}
          class="link link-hover py-1"
          title="Add the Gurdwara's public events to your calendar app"
        >
          Subscribe to calendar
        </a>
        <.link navigate={~p"/#donations"} class="link link-hover py-1">Donate</.link>
      </nav>
      <nav>
        <h6 class="footer-title">Gurdwara</h6>
        <.link navigate={~p"/about"} class="link link-hover py-1">About</.link>
        <.link navigate={~p"/gallery"} class="link link-hover py-1">Gallery</.link>
      </nav>
      <nav>
        <h6 class="footer-title">Contact</h6>
        <a class="flex items-center gap-1.5">
          <.icon name="hero-map-pin" class="size-4 shrink-0" />
          <p>470 Cecelia Rd Victoria, BC V8T 4T5</p>
        </a>
        <a class="flex items-center gap-1.5">
          <.icon name="hero-phone" class="size-4 shrink-0" />
          <p>+1 250 475-2280</p>
        </a>
        <a class="flex items-center gap-1.5">
          <.icon name="hero-envelope" class="size-4 shrink-0" />
          <p>singhsabhayyj@gmail.com</p>
        </a>
        <a class="flex items-center gap-1.5">
          <.icon name="hero-clock" class="size-4 shrink-0" />
          <p>Open daily, 4:30 AM – 8:00 PM</p>
        </a>
      </nav>
    </footer>
    <footer class="footer bg-base-200 text-base-content border-base-300 border-t px-10 py-4">
      <aside class="grid-flow-col items-center">
        <svg
          xmlns="http://www.w3.org/2000/svg"
          width="24"
          height="24"
          viewBox="0 0 24 24"
          fill="currentColor"
          stroke="currentColor"
          stroke-width="2"
          stroke-linecap="round"
          stroke-linejoin="round"
        >
          <path d="M18 22V2.8a.8.8 0 0 0-1.17-.71L5.45 7.78a.8.8 0 0 0 0 1.44L18 15.5" />
        </svg>
        <p>
          Gurdwara Singh Sabha<br /> Serving the Sikh community with devotion and compassion.
        </p>
      </aside>
      <nav class="md:place-self-center md:justify-self-end">
        <div class="grid grid-flow-col gap-4">
          <a
            :for={{brand, label, href} <- @socials}
            href={href}
            target="_blank"
            rel="noopener noreferrer"
            class="-m-2 p-2 transition-opacity hover:opacity-70"
            aria-label={label}
            title={label}
          >
            <.brand_icon name={brand} class="size-6" />
          </a>
        </div>
      </nav>
    </footer>
    """
  end

  # Calendar apps fetch webcal:// over HTTPS, so only offer it where the site has
  # HTTPS. In local dev the plain link downloads the .ics file instead.
  defp feed_url do
    url = url(~p"/calendar/feed.ics")

    if String.starts_with?(url, "https:"),
      do: String.replace(url, ~r/^https:/, "webcal:"),
      else: url
  end
end
