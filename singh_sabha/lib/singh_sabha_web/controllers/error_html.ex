defmodule SinghSabhaWeb.ErrorHTML do
  @moduledoc """
  Error pages for HTML requests: 404 and 500 get a styled page, anything else
  falls back to the plain status message. Rendered inside the root layout (see
  `render_errors` in config/config.exs), so they pick up the site's styles and theme.
  """
  use SinghSabhaWeb, :html

  embed_templates "error_html/*"

  def render(template, _assigns) do
    Phoenix.Controller.status_message_from_template(template)
  end

  attr :code, :string, required: true
  attr :title, :string, required: true
  slot :inner_block, required: true

  def error_page(assigns) do
    ~H"""
    <main id="main-content" class="flex flex-1 items-center justify-center px-6 py-16">
      <div class="w-full max-w-md text-center">
        <a href={~p"/"} class="inline-flex items-center gap-2 text-sm font-semibold">
          <svg
            xmlns="http://www.w3.org/2000/svg"
            viewBox="0 0 24 24"
            fill="currentColor"
            stroke="currentColor"
            stroke-width="2"
            stroke-linecap="round"
            stroke-linejoin="round"
            class="size-5"
            aria-hidden="true"
          >
            <path d="M18 22V2.8a.8.8 0 0 0-1.17-.71L5.45 7.78a.8.8 0 0 0 0 1.44L18 15.5" />
          </svg>
          Gurdwara Singh Sabha
        </a>

        <p class="mt-12 text-sm font-medium tabular-nums text-base-content/50">{@code}</p>
        <h1 class="mt-2 text-3xl font-bold tracking-tight">{@title}</h1>

        {render_slot(@inner_block)}
      </div>
    </main>
    """
  end
end
