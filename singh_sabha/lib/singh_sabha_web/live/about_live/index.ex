defmodule SinghSabhaWeb.AboutLive.Index do
  use SinghSabhaWeb, :live_view
  use SinghSabhaWeb, :html

  @milestones [
    %{
      when: "January 25, 1998",
      icon: "hero-calendar-days",
      text: "The first Gurdwara Sahib program was held."
    },
    %{
      when: "April 20, 1998",
      icon: "hero-document-text",
      text:
        "The Langar Hukamnama was issued at the Akal Takht Sahib. The Gurdwara was established during a time of deep division in the local sangat that followed, when a group of principled Gursikhs rose above conflict with a single shared purpose: to uphold Akal Takht Sahib's Rehat Maryada while preserving peace within the wider Sikh community."
    },
    %{
      when: "March 1999",
      icon: "hero-building-library",
      text:
        "The Gurdwara was formally registered as the Gurdwara Singh Sabha Society of Victoria."
    },
    %{
      when: "1999",
      icon: "hero-key",
      text:
        "The sangat purchased its first warehouse property, transforming a simple structure into a beacon of Sikhi for the growing community."
    },
    %{when: "2004 – 2005", icon: "hero-building-office-2", text: "Phase One was completed."},
    %{
      when: "2007 – 2008",
      icon: "hero-building-office-2",
      text: "The main Diwan Hall was completed."
    },
    %{
      when: "2010",
      icon: "hero-key",
      text: "An additional property at 482 Cecelia Road was purchased, securing future growth."
    },
    %{
      when: "2024",
      icon: "hero-key",
      text:
        "As the Gurdwara marked its 25th anniversary, the sangat was blessed with the acquisition of a new building valued at $5.8 million, a full circle journey completed exactly a quarter century after the sangat first gathered in that very same warehouse during the 300th Khalsa Sajna Diwas celebrations."
    }
  ]

  @principles [
    %{
      icon: "hero-heart",
      title: "Langar tradition",
      text:
        "Communal meals are served and eaten while seated on a matted floor. All participants must have their heads covered and shoes removed as a mark of respect."
    },
    %{
      icon: "hero-document-text",
      title: "Authority and code of conduct",
      text:
        "We recognize the supreme authority of Akal Takht Sahib and adhere to the Panth-approved Sikh Rehat Maryada (Code of Conduct)."
    },
    %{
      icon: "hero-user-group",
      title: "Promotion of Sikhism",
      text:
        "We actively promote Sikhism through Amrit Sanchar (Sikh baptism ceremony), youth programs, and other Gurmat activities."
    },
    %{
      icon: "hero-bookmark",
      title: "Guidelines for preaching",
      text:
        "All Katha, Kirtan, or teachings must be conducted by individuals who maintain Sikhi Saroop, with exceptions for youth educational programs."
    },
    %{
      icon: "hero-clipboard-document-list",
      title: "Duties in attendance of Guru Granth Sahib Ji",
      text:
        "Responsibilities such as performing Akhand Path or Sehaj Path must be carried out exclusively by Amritdhari Sikhs."
    }
  ]

  def render(assigns) do
    ~H"""
    <div class="mx-auto max-w-3xl space-y-12">
      <div class="space-y-1">
        <h1 class="text-3xl font-semibold tracking-tight">About</h1>
        <p class="text-sm text-base-content/60">
          Who we are, how our Gurdwara came to be, and the principles that guide us.
        </p>
      </div>

      <section class="space-y-4 text-base leading-7 text-base-content/80">
        <h2 class="text-lg font-semibold text-base-content">Gurdwara Singh Sabha Victoria</h2>
        <p>
          Established in 1999, Gurdwara Singh Sabha in Victoria is a non-profit organization
          dedicated to promoting Sikh principles and providing spiritual, social, and educational
          support to the community.
        </p>
        <p>
          Guided by the Akal Takht Sahib directive, the Gurdwara focuses on serving the needs of
          the Sikh community, especially those who are vulnerable, isolated, or at risk. Through
          services such as langar and educational programs in Sikh spirituality, ethics, and culture,
          the Gurdwara fosters unity, guidance, and a deeper connection to Sikh teachings.
        </p>
      </section>

      <section id="history" class="space-y-6">
        <div class="space-y-3">
          <h2 class="text-lg font-semibold">Our history</h2>
          <p class="text-base leading-7 text-base-content/80">
            For twenty five blessed years, Gurdwara Singh Sabha has stood as a lighthouse of Sikh
            discipline, unity, and unwavering devotion to Gurmat principles. What began in 1998 as a
            humble, faith driven effort has blossomed through courage, collective seva, and the
            unending grace of Guru Sahib.
          </p>
        </div>

        <ol id="history-timeline" class="relative ml-3 border-l border-base-300">
          <li :for={m <- @milestones} class="relative pb-8 pl-8 last:pb-0">
            <span class="absolute -left-3.5 top-0 flex size-7 items-center justify-center rounded-full border border-base-300 bg-base-100 text-base-content/70">
              <.icon name={m.icon} class="size-3.5" />
            </span>
            <time class="block text-sm font-semibold leading-7 tabular-nums">{m.when}</time>
            <p class="text-base leading-7 text-base-content/80">{m.text}</p>
          </li>
        </ol>

        <p class="text-base leading-7 text-base-content/80">
          Through careful planning and financial transparency, the Gurdwara has grown steadily with
          its sangat.
        </p>

        <.doc_link
          href="/documents/fctimes_february_2026.pdf"
          title="Read the full story"
          subtitle="February 2026 edition of Fateh Care Times"
        />
      </section>

      <section id="directive" class="space-y-4">
        <h2 class="text-lg font-semibold">The Akal Takht Sahib directive</h2>
        <p class="text-base leading-7 text-base-content/80">
          On April 20, 1998, a significant meeting was held at the Akal Takht Sahib in Amritsar,
          led by Jathedar Bhai Ranjit Singh. This gathering resulted in a Hukamnama (official edict)
          that reaffirmed a core Sikh tradition: Langar, the free community meal served in every
          Gurdwara, should be eaten while sitting on the floor.
        </p>
        <p class="text-base leading-7 text-base-content/80">
          This practice embodies two essential Sikh principles: <u class="key-phrase">humility and equality</u>, ensuring
          that everyone, regardless of background, sits and eats together as equals. Today, over
          99% of the world's 20,000+ Gurdwaras have embraced this directive.
        </p>
        <.doc_link
          href="/documents/langar_hukamnama_1998.pdf"
          title="Langar Hukamnama (1998)"
          subtitle="The original edict from the Akal Takht Sahib"
        />
      </section>

      <section id="principles" class="space-y-4">
        <h2 class="text-lg font-semibold">Our guiding principles</h2>
        <div class="grid gap-3 sm:grid-cols-2">
          <div
            :for={p <- @principles}
            class="flex gap-4 rounded-lg border border-base-300 p-4 last:odd:sm:col-span-2"
          >
            <span class="flex size-9 shrink-0 items-center justify-center rounded-md bg-base-200">
              <.icon name={p.icon} class="size-5 text-base-content/70" />
            </span>
            <div class="min-w-0 space-y-1">
              <h3 class="text-sm font-semibold">{p.title}</h3>
              <p class="text-sm leading-6 text-base-content/70">{p.text}</p>
            </div>
          </div>
        </div>
      </section>
    </div>
    """
  end

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "About")
     |> assign(:milestones, @milestones)
     |> assign(:principles, @principles)}
  end

  attr :href, :string, required: true
  attr :title, :string, required: true
  attr :subtitle, :string, required: true

  defp doc_link(assigns) do
    ~H"""
    <a
      href={@href}
      target="_blank"
      rel="noopener"
      class="flex items-center gap-4 rounded-lg border border-base-300 px-4 py-3 transition-colors hover:bg-base-200"
    >
      <span class="flex size-9 shrink-0 items-center justify-center rounded-md bg-base-200">
        <.icon name="hero-document-text" class="size-5 text-base-content/70" />
      </span>
      <span class="min-w-0 flex-1">
        <span class="block text-sm font-medium">{@title}</span>
        <span class="block truncate text-sm text-base-content/60">{@subtitle}</span>
      </span>
      <span class="text-xs text-base-content/50">PDF</span>
      <.icon name="hero-arrow-top-right-on-square" class="size-4 text-base-content/50" />
    </a>
    """
  end
end
