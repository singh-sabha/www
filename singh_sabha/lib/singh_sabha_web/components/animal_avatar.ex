defmodule SinghSabhaWeb.Components.AnimalAvatar do
  @moduledoc """
  Solid-fill animal avatars (in the spirit of Google Docs' anonymous animals).

  Each animal is a flat silhouette on a neutral circle. The silhouette is an SVG
  in `priv/static/images/animals/` used as a CSS mask over the theme's content
  colour, so it is dark on light and light on dark.

  Icons are from game-icons.net by Lorc, Delapouite and Caro Asercion,
  licensed CC BY 3.0 (https://creativecommons.org/licenses/by/3.0/).
  """
  use Phoenix.Component

  use Phoenix.VerifiedRoutes,
    endpoint: SinghSabhaWeb.Endpoint,
    router: SinghSabhaWeb.Router,
    statics: SinghSabhaWeb.static_paths()

  @animals ~w(
    Fox Owl Bear Wolf Eagle Deer Lynx Raven Swan Tiger
    Lion Bison Heron Finch Stag Badger Beaver Sparrow Flamingo Goose
  )

  @doc "All animal names, in the order used to pick one from a seed."
  def animals, do: @animals

  @doc "Deterministically picks an animal name for any seed."
  def animal_for(seed), do: Enum.at(@animals, rem(:erlang.phash2(seed), length(@animals)))

  attr :name, :string, default: nil, doc: ~s(a display name; "Anonymous Fox" selects the fox)
  attr :seed, :any, required: true, doc: "used to pick an animal when the name has none"
  attr :class, :any, default: "size-8"
  attr :rest, :global

  def animal_avatar(assigns) do
    animal = animal_from_name(assigns.name) || animal_for(assigns.seed)
    url = static_path(SinghSabhaWeb.Endpoint, "/images/animals/#{String.downcase(animal)}.svg")

    assigns =
      assigns
      |> assign(:animal, animal)
      |> assign(
        :mask,
        "mask: url(#{url}) center / contain no-repeat; -webkit-mask: url(#{url}) center / contain no-repeat"
      )

    ~H"""
    <span
      class={[
        "inline-flex shrink-0 items-center justify-center rounded-full border border-base-300 bg-base-200",
        @class
      ]}
      role="img"
      aria-label={@animal}
      {@rest}
    >
      <span class="block size-[62%] bg-base-content/75" style={@mask}></span>
    </span>
    """
  end

  defp animal_from_name("Anonymous " <> animal) when animal in @animals, do: animal
  defp animal_from_name(_), do: nil
end
