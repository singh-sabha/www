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
        <h1 class="text-3xl font-semibold tracking-tight">{@title}</h1>

        {render_slot(@inner_block)}
      </div>
    </main>
    """
  end
end
