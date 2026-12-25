defmodule SinghSabhaWeb.CoreComponents do
  @moduledoc """
  Provides core UI components.

  At first glance, this module may seem daunting, but its goal is to provide
  core building blocks for your application, such as tables, forms, and
  inputs. The components consist mostly of markup and are well-documented
  with doc strings and declarative assigns. You may customize and style
  them in any way you want, based on your application growth and needs.

  The foundation for styling is Tailwind CSS, a utility-first CSS framework,
  augmented with daisyUI, a Tailwind CSS plugin that provides UI components
  and themes. Here are useful references:

    * [daisyUI](https://daisyui.com/docs/intro/) - a good place to get
      started and see the available components.

    * [Tailwind CSS](https://tailwindcss.com) - the foundational framework
      we build on. You will use it for layout, sizing, flexbox, grid, and
      spacing.

    * [Heroicons](https://heroicons.com) - see `icon/1` for usage.

    * [Phoenix.Component](https://hexdocs.pm/phoenix_live_view/Phoenix.Component.html) -
      the component system used by Phoenix. Some components, such as `<.link>`
      and `<.form>`, are defined there.

  """
  use Phoenix.Component
  use Gettext, backend: SinghSabhaWeb.Gettext

  alias Phoenix.LiveView.JS
  alias SinghSabhaWeb.Helpers.{Colour, EventForm}

  @doc """
  Renders flash notices.

  ## Examples

      <.flash kind={:info} flash={@flash} />
      <.flash kind={:info} phx-mounted={show("#flash")}>Welcome Back!</.flash>
  """
  attr :id, :string, doc: "the optional id of flash container"
  attr :flash, :map, default: %{}, doc: "the map of flash messages to display"
  attr :title, :string, default: nil

  attr :kind, :atom,
    values: [:info, :warning, :success, :error],
    doc: "used for styling and flash lookup"

  attr :rest, :global, doc: "the arbitrary HTML attributes to add to the flash container"

  slot :inner_block, doc: "the optional inner block that renders the flash message"

  def flash(assigns) do
    assigns =
      assigns
      |> assign_new(:id, fn -> "flash-#{assigns.kind}" end)
      # Flash messages close on their own (errors stay up longer); the
      # connection notices, which pass their own text, stay until fixed.
      |> assign(:auto_close, assigns.inner_block == [])
      |> assign(:duration, if(assigns.kind == :error, do: 8000, else: 5000))

    ~H"""
    <div
      :if={msg = render_slot(@inner_block) || Phoenix.Flash.get(@flash, @kind)}
      id={@id}
      phx-click={JS.push("lv:clear-flash", value: %{key: @kind}) |> hide("##{@id}")}
      role="alert"
      class="toast toast-top toast-end z-50 mt-16"
      phx-hook={@auto_close && "AutoCloseFlash"}
      {@rest}
    >
      <div class={[
        "alert relative w-80 sm:w-96 max-w-80 sm:max-w-96 overflow-hidden text-wrap",
        @kind == :info && Colour.alert_colour(:blue),
        @kind == :warning && Colour.alert_colour(:yellow),
        @kind == :success && Colour.alert_colour(:green),
        @kind == :error && Colour.alert_colour(:red)
      ]}>
        <.icon
          :if={@kind == :info}
          name="hero-information-circle"
          class={["size-5 shrink-0", Colour.icon_colour(:blue)]}
        />
        <.icon
          :if={@kind == :warning}
          name="hero-exclamation-triangle"
          class={["size-5 shrink-0", Colour.icon_colour(:yellow)]}
        />
        <.icon
          :if={@kind == :success}
          name="hero-check-circle"
          class={["size-5 shrink-0", Colour.icon_colour(:green)]}
        />
        <.icon
          :if={@kind == :error}
          name="hero-exclamation-circle"
          class={["size-5 shrink-0", Colour.icon_colour(:red)]}
        />
        <div>
          <p :if={@title} class="font-semibold">{@title}</p>
          <p>{msg}</p>
        </div>
        <div class="flex-1" />
        <button type="button" class="group self-start cursor-pointer" aria-label={gettext("close")}>
          <.icon name="hero-x-mark" class="size-5 opacity-40 group-hover:opacity-70" />
        </button>
        <div
          :if={@auto_close}
          data-flash-countdown
          class="flash-countdown absolute inset-x-0 bottom-0 h-0.5 origin-left bg-base-content/30"
          style={"animation-duration: #{@duration}ms"}
        />
      </div>
    </div>
    """
  end

  @doc """
  Renders the shared modal shell: close button, header, then content.

  Put the content in `modal_body/1` and the actions in `modal_footer/1`, wrapping
  both in a form when the modal submits one. Use the `:header` slot instead of
  `title` for a custom header.

  ## Examples

      <.modal_frame title="Edit event" subtitle="Change the details." on_close={JS.patch(~p"/calendar")}>
        <.modal_body>...</.modal_body>
        <.modal_footer><.button class="btn btn-primary">Save</.button></.modal_footer>
      </.modal_frame>
  """
  attr :title, :string, default: nil
  attr :subtitle, :string, default: nil
  attr :on_close, JS, required: true
  attr :size, :string, default: "md", values: ~w(md lg)
  slot :header
  slot :inner_block, required: true

  def modal_frame(assigns) do
    ~H"""
    <div class={["modal-box p-0", @size == "lg" && "max-w-4xl", @size == "md" && "max-w-xl"]}>
      <button
        type="button"
        class="btn btn-sm btn-circle btn-ghost absolute right-3 top-3"
        aria-label="Close"
        phx-click={@on_close}
      >
        <.icon name="hero-x-mark" class="size-4" />
      </button>

      <header class="space-y-1 border-b border-base-300 p-6 pr-14">
        <%= if @header != [] do %>
          {render_slot(@header)}
        <% else %>
          <h3 class="text-xl font-semibold leading-tight tracking-tight">{@title}</h3>
          <p :if={@subtitle} class="text-sm text-base-content/70">{@subtitle}</p>
        <% end %>
      </header>

      {render_slot(@inner_block)}
    </div>
    """
  end

  attr :class, :any, default: nil
  slot :inner_block, required: true

  def modal_body(assigns) do
    ~H"""
    <div class={["p-6", @class]}>{render_slot(@inner_block)}</div>
    """
  end

  @doc """
  Cloudflare Turnstile, framed like a form field. It runs in the background and
  only appears when Cloudflare needs the visitor to click (interaction-only), or
  when there's an error. Put it inside a form; the token is submitted as
  `cf-turnstile-response`. Reset it after a failed submit by pushing
  `"turnstile:reset"` from the server.
  """
  attr :id, :string, required: true
  attr :class, :any, default: nil
  attr :error, :string, default: nil
  attr :action, :string, default: nil, doc: "label for Cloudflare analytics, e.g. signup"

  def turnstile(assigns) do
    assigns = assign(assigns, :site_key, SinghSabha.Turnstile.site_key())

    ~H"""
    <div id={"#{@id}-field"} class={["fieldset mb-2", @class, !@error && "hidden"]}>
      <span class="label mb-1">Let us know you're human</span>
      <div
        id={@id}
        phx-hook="Turnstile"
        phx-update="ignore"
        data-sitekey={@site_key}
        data-action={@action}
        class={[
          "turnstile-frame h-[65px] w-full overflow-hidden rounded-field border bg-base-200",
          if(@error, do: "border-error", else: "border-base-300")
        ]}
      >
      </div>
      <p :if={@error} id="turnstile-error" class="mt-1.5 flex items-center gap-2 text-sm text-error">
        <.icon name="hero-exclamation-circle" class="size-5" /> {@error}
      </p>
    </div>
    """
  end

  @doc "What log in and register show once the email link is on its way."
  attr :email, :string, required: true
  attr :resend, :string, default: "resend", doc: "event for the resend button"
  attr :reset, :string, default: "reset", doc: "event for using a different email"
  slot :inner_block

  def check_email(assigns) do
    ~H"""
    <div id="check-email" class="text-center">
      <.icon name="hero-envelope" class="size-6 text-base-content/60" />
      <p class="mt-3 text-sm text-base-content/80">
        We've sent a link to <span class="font-medium text-base-content">{@email}</span>.
        It works once and expires soon.
      </p>
      <p :if={@inner_block != []} class="mt-2 text-xs text-base-content/60">
        {render_slot(@inner_block)}
      </p>
      <div class="mt-6 flex flex-col gap-2">
        <button type="button" phx-click={@resend} class="btn w-full border-base-300">
          Resend the link
        </button>
        <button
          type="button"
          phx-click={@reset}
          class="text-sm text-base-content/70 hover:text-base-content hover:underline"
        >
          Use a different email
        </button>
      </div>
    </div>
    """
  end

  slot :inner_block, required: true

  def modal_footer(assigns) do
    ~H"""
    <div class="sticky bottom-0 z-10 flex items-center justify-end gap-2 border-t border-base-300 bg-base-100 px-6 py-4">
      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc """
  Renders a bordered list of labelled details, as used in the event modals.
  """
  slot :inner_block, required: true

  def detail_list(assigns) do
    ~H"""
    <dl class="divide-y divide-base-300 rounded-lg border border-base-300 text-sm">
      {render_slot(@inner_block)}
    </dl>
    """
  end

  attr :icon, :string, required: true
  attr :label, :string, required: true
  slot :inner_block, required: true

  def detail_item(assigns) do
    ~H"""
    <div class="flex items-start gap-3 px-4 py-3">
      <.icon name={@icon} class="mt-0.5 size-4 shrink-0 text-base-content/60" />
      <dt class="w-20 shrink-0 text-base-content/60">{@label}</dt>
      <dd class="min-w-0 flex-1 break-words">{render_slot(@inner_block)}</dd>
    </div>
    """
  end

  @doc """
  Underlined tabs that patch the URL, with an optional count pill per tab.
  Each tab is a map with `:key`, `:label`, `:icon`, `:path`, and optionally
  `:count` and `:accent` (a solid count pill, for lists that need action).
  """
  attr :id, :string, required: true
  attr :label, :string, required: true
  attr :tabs, :list, required: true
  attr :current, :string, required: true

  def tab_nav(assigns) do
    ~H"""
    <nav
      id={@id}
      class="flex gap-1 overflow-x-auto overflow-y-hidden shadow-[inset_0_-1px_0_var(--color-base-300)]"
      aria-label={@label}
    >
      <.link
        :for={tab <- @tabs}
        patch={tab.path}
        aria-current={@current == tab.key && "page"}
        class={[
          "flex shrink-0 items-center gap-2 border-b-2 px-3 py-2.5 text-sm transition-colors",
          if(@current == tab.key,
            do: "border-base-content font-medium text-base-content",
            else: "border-transparent text-base-content/60 hover:text-base-content"
          )
        ]}
      >
        <.icon name={tab.icon} class="hidden size-4 sm:inline-block" />
        {tab.label}
        <span
          :if={(tab[:count] || 0) > 0}
          class={[
            "rounded-full px-1.5 text-xs tabular-nums",
            if(tab[:accent], do: "bg-base-content text-base-100", else: "bg-base-200")
          ]}
        >
          {tab.count}
        </span>
      </.link>
    </nav>
    """
  end

  @doc "A small calendar-page tile: month on a coloured band, day below."
  attr :date, Date, required: true

  def date_tile(assigns) do
    ~H"""
    <div class="flex size-12 shrink-0 flex-col overflow-hidden rounded-lg border border-base-300 sm:size-14">
      <p class="flex h-5 w-full items-center justify-center bg-primary text-center text-[10px] font-semibold uppercase text-primary-content sm:h-6 sm:text-xs">
        {Calendar.strftime(@date, "%b")}
      </p>
      <p class="flex w-full flex-1 items-center justify-center text-base font-bold tabular-nums sm:text-lg">
        {@date.day}
      </p>
    </div>
    """
  end

  @doc """
  Renders the centred title + description used at the top of each home page section.

  ## Examples

      <.section_header title="Our services" description="Explore or book any service." />
  """
  attr :title, :string, required: true
  attr :description, :string, default: nil
  slot :leading, doc: "optional content before the title, such as a live indicator"
  slot :badge, doc: "optional content after the title, such as a count"

  def section_header(assigns) do
    ~H"""
    <div class="space-y-2 text-center">
      <div class="flex items-center justify-center gap-2">
        {render_slot(@leading)}
        <h2 class="text-2xl font-semibold tracking-tight">{@title}</h2>
        {render_slot(@badge)}
      </div>
      <p :if={@description} class="text-sm text-base-content/60">{@description}</p>
    </div>
    """
  end

  @doc """
  Renders the "All day" toggle plus start/end inputs for an event form.

  Inputs switch between date and datetime-local depending on the toggle, which
  is driven by the form's `phx-change`.
  """
  attr :form, :any, required: true
  attr :label, :string, default: "When"

  def event_time_fields(assigns) do
    all_day? = Phoenix.HTML.Form.normalize_value("checkbox", assigns.form[:all_day].value)

    assigns =
      assigns
      |> assign(:all_day?, all_day?)
      |> assign(
        :start_value,
        EventForm.input_value(assigns.form[:start].value, all_day?, "09:00")
      )
      |> assign(:end_value, EventForm.input_value(assigns.form[:end].value, all_day?, "10:00"))

    ~H"""
    <div role="group" aria-label={@label} class="mb-2">
      <div class="flex items-center justify-between gap-4">
        <p class="text-sm font-semibold">{@label}</p>
        <label class="flex cursor-pointer items-center gap-2 text-sm text-base-content/70">
          <input type="hidden" name={@form[:all_day].name} value="false" />
          <input
            type="checkbox"
            id={@form[:all_day].id}
            name={@form[:all_day].name}
            value="true"
            checked={@all_day?}
            class="checkbox checkbox-sm"
          /> All day
        </label>
      </div>
      <div class="grid grid-cols-1 gap-x-4 sm:grid-cols-2">
        <.input
          field={@form[:start]}
          type={if @all_day?, do: "date", else: "datetime-local"}
          value={@start_value}
          label={if @all_day?, do: "Start date", else: "Start time"}
          required
        />
        <.input
          field={@form[:end]}
          type={if @all_day?, do: "date", else: "datetime-local"}
          value={@end_value}
          label={if @all_day?, do: "End date", else: "End time"}
          required
        />
      </div>
    </div>
    """
  end

  @doc """
  Renders a button with navigation support.

  ## Examples

      <.button>Send!</.button>
      <.button phx-click="go" variant="primary">Send!</.button>
      <.button navigate={~p"/"}>Home</.button>
  """
  attr :rest, :global, include: ~w(href navigate patch method download name value disabled)
  attr :class, :any
  attr :variant, :string, values: ~w(primary)
  slot :inner_block, required: true

  def button(%{rest: rest} = assigns) do
    variants = %{"primary" => "btn-primary", nil => "border-base-300"}

    assigns =
      assign_new(assigns, :class, fn ->
        ["btn", Map.fetch!(variants, assigns[:variant])]
      end)

    if rest[:href] || rest[:navigate] || rest[:patch] do
      ~H"""
      <.link class={@class} {@rest}>
        {render_slot(@inner_block)}
      </.link>
      """
    else
      ~H"""
      <button class={@class} {@rest}>
        {render_slot(@inner_block)}
      </button>
      """
    end
  end

  @doc """
  Renders an input with label and error messages.

  A `Phoenix.HTML.FormField` may be passed as argument,
  which is used to retrieve the input name, id, and values.
  Otherwise all attributes may be passed explicitly.

  ## Types

  This function accepts all HTML input types, considering that:

    * You may also set `type="select"` to render a `<select>` tag

    * `type="checkbox"` is used exclusively to render boolean values

    * For live file uploads, see `Phoenix.Component.live_file_input/1`

  See https://developer.mozilla.org/en-US/docs/Web/HTML/Element/input
  for more information. Unsupported types, such as radio, are best
  written directly in your templates.

  ## Examples

  ```heex
  <.input field={@form[:email]} type="email" />
  <.input name="my-input" errors={["oh no!"]} />
  ```

  ## Select type

  When using `type="select"`, you must pass the `options` and optionally
  a `value` to mark which option should be preselected.

  ```heex
  <.input field={@form[:user_type]} type="select" options={["Admin": "admin", "User": "user"]} />
  ```

  For more information on what kind of data can be passed to `options` see
  [`options_for_select`](https://hexdocs.pm/phoenix_html/Phoenix.HTML.Form.html#options_for_select/2).
  """
  attr :id, :any, default: nil
  attr :name, :any
  attr :label, :string, default: nil
  attr :value, :any

  attr :type, :string,
    default: "text",
    values: ~w(checkbox color date datetime-local email file month number password
               search select tel text textarea time url week hidden)

  attr :field, Phoenix.HTML.FormField,
    doc: "a form field struct retrieved from the form, for example: @form[:email]"

  attr :errors, :list, default: []
  attr :checked, :boolean, doc: "the checked flag for checkbox inputs"
  attr :prompt, :string, default: nil, doc: "the prompt for select inputs"
  attr :options, :list, doc: "the options to pass to Phoenix.HTML.Form.options_for_select/2"
  attr :multiple, :boolean, default: false, doc: "the multiple flag for select inputs"
  attr :class, :any, default: nil, doc: "the input class to use over defaults"
  attr :error_class, :any, default: nil, doc: "the input error class to use over defaults"

  attr :rest, :global,
    include: ~w(accept autocomplete capture cols disabled form list max maxlength min minlength
                multiple pattern placeholder readonly required rows size step)

  def input(%{field: %Phoenix.HTML.FormField{} = field} = assigns) do
    errors = if Phoenix.Component.used_input?(field), do: field.errors, else: []

    assigns
    |> assign(field: nil, id: assigns.id || field.id)
    |> assign(:errors, Enum.map(errors, &translate_error(&1)))
    |> assign_new(:name, fn -> if assigns.multiple, do: field.name <> "[]", else: field.name end)
    |> assign_new(:value, fn -> field.value end)
    |> input()
  end

  def input(%{type: "hidden"} = assigns) do
    ~H"""
    <input type="hidden" id={@id} name={@name} value={@value} {@rest} />
    """
  end

  def input(%{type: "checkbox"} = assigns) do
    assigns =
      assign_new(assigns, :checked, fn ->
        Phoenix.HTML.Form.normalize_value("checkbox", assigns[:value])
      end)

    ~H"""
    <div class="fieldset mb-2">
      <label>
        <input
          type="hidden"
          name={@name}
          value="false"
          disabled={@rest[:disabled]}
          form={@rest[:form]}
        />
        <span class="label items-start whitespace-normal leading-snug">
          <input
            type="checkbox"
            id={@id}
            name={@name}
            value="true"
            checked={@checked}
            class={@class || "checkbox checkbox-sm mt-px shrink-0"}
            {@rest}
          />{@label}
        </span>
      </label>
      <.error :for={msg <- @errors}>{msg}</.error>
    </div>
    """
  end

  def input(%{type: "select"} = assigns) do
    ~H"""
    <div class="fieldset mb-2">
      <label>
        <span :if={@label} class="label mb-1">{@label}</span>
        <select
          id={@id}
          name={@name}
          class={[@class || "w-full select", @errors != [] && (@error_class || "select-error")]}
          multiple={@multiple}
          {@rest}
        >
          <option :if={@prompt} value="">{@prompt}</option>
          {Phoenix.HTML.Form.options_for_select(@options, @value)}
        </select>
      </label>
      <.error :for={msg <- @errors}>{msg}</.error>
    </div>
    """
  end

  def input(%{type: "textarea"} = assigns) do
    ~H"""
    <div class="fieldset mb-2">
      <label>
        <span :if={@label} class="label mb-1">{@label}</span>
        <textarea
          id={@id}
          name={@name}
          class={[
            @class || "w-full textarea",
            @errors != [] && (@error_class || "textarea-error")
          ]}
          {@rest}
        >{Phoenix.HTML.Form.normalize_value("textarea", @value)}</textarea>
      </label>
      <.error :for={msg <- @errors}>{msg}</.error>
    </div>
    """
  end

  # All other inputs text, datetime-local, url, password, etc. are handled here...
  def input(assigns) do
    ~H"""
    <div class="fieldset mb-2">
      <label>
        <span :if={@label} class="label mb-1">{@label}</span>
        <input
          type={@type}
          name={@name}
          id={@id}
          value={Phoenix.HTML.Form.normalize_value(@type, @value)}
          class={[
            @class || "w-full input",
            @errors != [] && (@error_class || "input-error")
          ]}
          {@rest}
        />
      </label>
      <.error :for={msg <- @errors}>{msg}</.error>
    </div>
    """
  end

  # Helper used by inputs to generate form errors
  defp error(assigns) do
    ~H"""
    <p class="mt-1.5 flex gap-2 items-center text-sm text-error">
      <.icon name="hero-exclamation-circle" class="size-5" />
      {render_slot(@inner_block)}
    </p>
    """
  end

  @doc """
  Renders a header with title.
  """
  slot :inner_block, required: true
  slot :subtitle
  slot :actions

  def header(assigns) do
    ~H"""
    <header class={[@actions != [] && "flex items-center justify-between gap-6", "pb-4"]}>
      <div>
        <h1 class="text-2xl font-semibold tracking-tight leading-9">
          {render_slot(@inner_block)}
        </h1>
        <p :if={@subtitle != []} class="text-sm text-base-content/70">
          {render_slot(@subtitle)}
        </p>
      </div>
      <div class="flex-none">{render_slot(@actions)}</div>
    </header>
    """
  end

  @doc """
  Renders a table with generic styling.

  ## Examples

      <.table id="users" rows={@users}>
        <:col :let={user} label="id">{user.id}</:col>
        <:col :let={user} label="username">{user.username}</:col>
      </.table>
  """
  attr :id, :string, required: true
  attr :rows, :list, required: true
  attr :row_id, :any, default: nil, doc: "the function for generating the row id"
  attr :row_click, :any, default: nil, doc: "the function for handling phx-click on each row"

  attr :row_item, :any,
    default: &Function.identity/1,
    doc: "the function for mapping each row before calling the :col and :action slots"

  slot :col, required: true do
    attr :label, :string
  end

  slot :action, doc: "the slot for showing user actions in the last table column"

  def table(assigns) do
    assigns =
      with %{rows: %Phoenix.LiveView.LiveStream{}} <- assigns do
        assign(assigns, row_id: assigns.row_id || fn {id, _item} -> id end)
      end

    ~H"""
    <table class="table table-zebra">
      <thead>
        <tr>
          <th :for={col <- @col}>{col[:label]}</th>
          <th :if={@action != []}>
            <span class="sr-only">{gettext("Actions")}</span>
          </th>
        </tr>
      </thead>
      <tbody id={@id} phx-update={is_struct(@rows, Phoenix.LiveView.LiveStream) && "stream"}>
        <tr :for={row <- @rows} id={@row_id && @row_id.(row)}>
          <td
            :for={col <- @col}
            phx-click={@row_click && @row_click.(row)}
            class={@row_click && "hover:cursor-pointer"}
          >
            {render_slot(col, @row_item.(row))}
          </td>
          <td :if={@action != []} class="w-0 font-semibold">
            <div class="flex gap-4">
              <%= for action <- @action do %>
                {render_slot(action, @row_item.(row))}
              <% end %>
            </div>
          </td>
        </tr>
      </tbody>
    </table>
    """
  end

  @doc """
  Renders a data list.

  ## Examples

      <.list>
        <:item title="Title">{@post.title}</:item>
        <:item title="Views">{@post.views}</:item>
      </.list>
  """
  slot :item, required: true do
    attr :title, :string, required: true
  end

  def list(assigns) do
    ~H"""
    <ul class="list">
      <li :for={item <- @item} class="list-row">
        <div class="list-col-grow">
          <div class="font-bold">{item.title}</div>
          <div>{render_slot(item)}</div>
        </div>
      </li>
    </ul>
    """
  end

  @brand_paths %{
    "youtube" =>
      "M23.498 6.186a3.016 3.016 0 0 0-2.122-2.136C19.505 3.545 12 3.545 12 3.545s-7.505 0-9.377.505A3.017 3.017 0 0 0 .502 6.186C0 8.07 0 12 0 12s0 3.93.502 5.814a3.016 3.016 0 0 0 2.122 2.136c1.871.505 9.376.505 9.376.505s7.505 0 9.377-.505a3.015 3.015 0 0 0 2.122-2.136C24 15.93 24 12 24 12s0-3.93-.502-5.814zM9.545 15.568V8.432L15.818 12l-6.273 3.568z",
    "facebook" =>
      "M9.101 23.691v-7.98H6.627v-3.667h2.474v-1.58c0-4.085 1.848-5.978 5.858-5.978.401 0 .955.042 1.468.103a8.68 8.68 0 0 1 1.141.195v3.325a8.623 8.623 0 0 0-.653-.036 26.805 26.805 0 0 0-.733-.009c-.707 0-1.259.096-1.675.309a1.686 1.686 0 0 0-.679.622c-.258.42-.374.995-.374 1.752v1.297h3.919l-.386 2.103-.287 1.564h-3.246v8.245C19.396 23.238 24 18.179 24 12.044c0-6.627-5.373-12-12-12s-12 5.373-12 12c0 5.628 3.874 10.35 9.101 11.647Z",
    "whatsapp" =>
      "M17.472 14.382c-.297-.149-1.758-.867-2.03-.967-.273-.099-.471-.148-.67.15-.197.297-.767.966-.94 1.164-.173.199-.347.223-.644.075-.297-.15-1.255-.463-2.39-1.475-.883-.788-1.48-1.761-1.653-2.059-.173-.297-.018-.458.13-.606.134-.133.298-.347.446-.52.149-.174.198-.298.298-.497.099-.198.05-.371-.025-.52-.075-.149-.669-1.612-.916-2.207-.242-.579-.487-.5-.669-.51-.173-.008-.371-.01-.57-.01-.198 0-.52.074-.792.372-.272.297-1.04 1.016-1.04 2.479 0 1.462 1.065 2.875 1.213 3.074.149.198 2.096 3.2 5.077 4.487.709.306 1.262.489 1.694.625.712.227 1.36.195 1.871.118.571-.085 1.758-.719 2.006-1.413.248-.694.248-1.289.173-1.413-.074-.124-.272-.198-.57-.347m-5.421 7.403h-.004a9.87 9.87 0 01-5.031-1.378l-.361-.214-3.741.982.998-3.648-.235-.374a9.86 9.86 0 01-1.51-5.26c.001-5.45 4.436-9.884 9.888-9.884 2.64 0 5.122 1.03 6.988 2.898a9.825 9.825 0 012.893 6.994c-.003 5.45-4.437 9.884-9.885 9.884m8.413-18.297A11.815 11.815 0 0012.05 0C5.495 0 .16 5.335.157 11.892c0 2.096.547 4.142 1.588 5.945L.057 24l6.305-1.654a11.882 11.882 0 005.683 1.448h.005c6.554 0 11.89-5.335 11.893-11.893a11.821 11.821 0 00-3.48-8.413Z",
    "github" =>
      "M12 .297c-6.63 0-12 5.373-12 12 0 5.303 3.438 9.8 8.205 11.385.6.113.82-.258.82-.577 0-.285-.01-1.04-.015-2.04-3.338.724-4.042-1.61-4.042-1.61C4.422 18.07 3.633 17.7 3.633 17.7c-1.087-.744.084-.729.084-.729 1.205.084 1.838 1.236 1.838 1.236 1.07 1.835 2.809 1.305 3.495.998.108-.776.417-1.305.76-1.605-2.665-.3-5.466-1.332-5.466-5.93 0-1.31.465-2.38 1.235-3.22-.135-.303-.54-1.523.105-3.176 0 0 1.005-.322 3.3 1.23.96-.267 1.98-.399 3-.405 1.02.006 2.04.138 3 .405 2.28-1.552 3.285-1.23 3.285-1.23.645 1.653.24 2.873.12 3.176.765.84 1.23 1.91 1.23 3.22 0 4.61-2.805 5.625-5.475 5.92.42.36.81 1.096.81 2.22 0 1.606-.015 2.896-.015 3.286 0 .315.21.69.825.57C20.565 22.092 24 17.592 24 12.297c0-6.627-5.373-12-12-12",
    "google" =>
      "M12.48 10.92v3.28h7.84c-.24 1.84-.853 3.187-1.787 4.133-1.147 1.147-2.933 2.4-6.053 2.4-4.827 0-8.6-3.893-8.6-8.72s3.773-8.72 8.6-8.72c2.6 0 4.507 1.027 5.907 2.347l2.307-2.307C18.747 1.44 16.133 0 12.48 0 5.867 0 .307 5.387.307 12s5.56 12 12.173 12c3.573 0 6.267-1.173 8.373-3.36 2.16-2.16 2.84-5.213 2.84-7.667 0-.76-.053-1.467-.173-2.053H12.48z",
    "apple" =>
      "M12.152 6.896c-.948 0-2.415-1.078-3.96-1.04-2.04.027-3.91 1.183-4.961 3.014-2.117 3.675-.546 9.103 1.519 12.09 1.013 1.454 2.208 3.09 3.792 3.039 1.52-.065 2.09-.987 3.935-.987 1.831 0 2.35.987 3.96.948 1.637-.026 2.676-1.48 3.676-2.948 1.156-1.688 1.636-3.325 1.662-3.415-.039-.013-3.182-1.221-3.22-4.857-.026-3.04 2.48-4.494 2.597-4.559-1.429-2.09-3.623-2.324-4.39-2.376-2-.156-3.675 1.09-4.61 1.09zM15.53 3.83c.843-1.012 1.4-2.427 1.245-3.83-1.207.052-2.662.805-3.532 1.818-.78.896-1.454 2.338-1.273 3.714 1.338.104 2.715-.688 3.559-1.701"
  }

  @doc "The Gurdwara's flag mark."
  attr :class, :any, default: "size-4"

  def flag_icon(assigns) do
    ~H"""
    <svg
      xmlns="http://www.w3.org/2000/svg"
      viewBox="0 0 24 24"
      fill="currentColor"
      stroke="currentColor"
      stroke-width="2"
      stroke-linecap="round"
      stroke-linejoin="round"
      class={@class}
      aria-hidden="true"
    >
      <path d="M18 22V2.8a.8.8 0 0 0-1.17-.71L5.45 7.78a.8.8 0 0 0 0 1.44L18 15.5" />
    </svg>
    """
  end

  @doc """
  Who an event is for: the family's name, the Gurdwara (with its flag) for its
  own programmes, or a muted "Private booking" when the name is hidden.
  """
  attr :event, :map, required: true
  attr :scope, :any, default: nil

  def event_host(assigns) do
    assigns =
      assign(assigns, :host, SinghSabhaWeb.Helpers.Event.host(assigns.event, assigns.scope))

    ~H"""
    <span class="inline-flex min-w-0 items-center gap-1.5">
      <%= case @host do %>
        <% :gurdwara -> %>
          <.flag_icon class="size-3.5 shrink-0" />
          <span class="truncate">The Gurdwara</span>
        <% :private -> %>
          <.icon name="hero-lock-closed" class="size-3.5 shrink-0 text-base-content/50" />
          <span class="truncate text-base-content/60">Private booking</span>
        <% name -> %>
          <span class="truncate">{name}</span>
      <% end %>
    </span>
    """
  end

  @doc """
  The frame for log-in, registration and confirmation: a centred title and
  subtitle, the form, and an optional line under it.
  """
  attr :title, :string, required: true
  attr :id, :string, default: nil
  slot :subtitle
  slot :inner_block, required: true
  slot :footer

  def auth_card(assigns) do
    ~H"""
    <div id={@id} class="flex flex-1 items-center justify-center px-6 py-16">
      <div class="w-full max-w-sm">
        <div class="text-center">
          <h1 class="text-3xl font-semibold tracking-tight">{@title}</h1>
          <p :if={@subtitle != []} class="mt-3 text-balance text-base-content/70">
            {render_slot(@subtitle)}
          </p>
        </div>
        <div class="mt-8 rounded-xl border border-base-300 p-6">{render_slot(@inner_block)}</div>
        <p :if={@footer != []} class="mt-8 text-center text-sm text-base-content/70">
          {render_slot(@footer)}
        </p>
      </div>
    </div>
    """
  end

  @doc """
  Renders a monochrome brand logo (from Simple Icons) in the current text colour.

  ## Examples

      <.brand_icon name="google" class="size-4" />
  """
  attr :name, :string, required: true, values: ~w(google apple youtube facebook whatsapp github)
  attr :class, :any, default: "size-4"

  def brand_icon(assigns) do
    assigns = assign(assigns, :path, Map.fetch!(@brand_paths, assigns.name))

    ~H"""
    <svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true" class={["shrink-0", @class]}>
      <path d={@path} />
    </svg>
    """
  end

  @doc """
  Renders a [Heroicon](https://heroicons.com).

  Heroicons come in three styles – outline, solid, and mini.
  By default, the outline style is used, but solid and mini may
  be applied by using the `-solid` and `-mini` suffix.

  You can customize the size and colors of the icons by setting
  width, height, and background color classes.

  Icons are extracted from the `deps/heroicons` directory and bundled within
  your compiled app.css by the plugin in `assets/vendor/heroicons.js`.

  ## Examples

      <.icon name="hero-x-mark" />
      <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
  """
  attr :name, :string, required: true
  attr :class, :any, default: "size-4"

  def icon(%{name: "hero-" <> _} = assigns) do
    ~H"""
    <span class={[@name, @class]} />
    """
  end

  ## JS Commands

  def show(js \\ %JS{}, selector) do
    JS.show(js,
      to: selector,
      time: 300,
      transition:
        {"transition-all ease-out duration-300",
         "opacity-0 translate-y-4 sm:translate-y-0 sm:scale-95",
         "opacity-100 translate-y-0 sm:scale-100"}
    )
  end

  def hide(js \\ %JS{}, selector) do
    JS.hide(js,
      to: selector,
      time: 200,
      transition:
        {"transition-all ease-in duration-200", "opacity-100 translate-y-0 sm:scale-100",
         "opacity-0 translate-y-4 sm:translate-y-0 sm:scale-95"}
    )
  end

  @doc """
  Translates an error message using gettext.
  """
  def translate_error({msg, opts}) do
    # When using gettext, we typically pass the strings we want
    # to translate as a static argument:
    #
    #     # Translate the number of files with plural rules
    #     dngettext("errors", "1 file", "%{count} files", count)
    #
    # However the error messages in our forms and APIs are generated
    # dynamically, so we need to translate them by calling Gettext
    # with our gettext backend as first argument. Translations are
    # available in the errors.po file (as we use the "errors" domain).
    if count = opts[:count] do
      Gettext.dngettext(SinghSabhaWeb.Gettext, "errors", msg, msg, count, opts)
    else
      Gettext.dgettext(SinghSabhaWeb.Gettext, "errors", msg, opts)
    end
  end

  @doc """
  Translates the errors for a field from a keyword list of errors.
  """
  def translate_errors(errors, field) when is_list(errors) do
    for {^field, {msg, opts}} <- errors, do: translate_error({msg, opts})
  end
end
