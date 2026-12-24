defmodule SinghSabhaWeb.NavbarLive.Index do
  use SinghSabhaWeb, :live_view

  alias SinghSabhaWeb.Helpers.User

  alias SinghSabha.Events

  def render(assigns) do
    ~H"""
    <div class="navbar bg-base-100 border-b border-base-300 sticky top-0 z-50">
      <div class="navbar-start">
        <div class="dropdown">
          <div tabindex="0" role="button" class="btn btn-ghost btn-circle lg:hidden">
            <.icon name="hero-bars-3" />
          </div>
          <ul
            tabindex="0"
            class="menu menu-md dropdown-content bg-base-100 rounded-box z-1 mt-3 w-52 p-2 shadow"
          >
            <li><.link navigate={~p"/calendar"}>Calendar</.link></li>
            <li><.link navigate={~p"/about"}>About</.link></li>
            <li><.link navigate={~p"/gallery"}>Gallery</.link></li>
          </ul>
        </div>
        <.link navigate={~p"/"} class="btn btn-ghost text-xl hidden lg:flex">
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
          Gurdwara Singh Sabha
        </.link>
      </div>
      <div class="navbar-center hidden lg:flex">
        <ul class="menu menu-horizontal px-1">
          <li><.link navigate={~p"/calendar"}>Calendar</.link></li>
          <li><.link navigate={~p"/about"}>About</.link></li>
          <li><.link navigate={~p"/gallery"}>Gallery</.link></li>
        </ul>
      </div>
      <div class="navbar-end gap-1">
        <.link
          :if={@live?}
          id="navbar-live"
          href={~p"/#live-stream"}
          class="btn btn-sm gap-2 rounded-full border-base-300 bg-base-100 font-semibold"
        >
          <SinghSabhaWeb.HomeLive.Sections.LiveStream.live_dot /> Live
          <span class="sr-only">: watch the live stream</span>
        </.link>
        <SinghSabhaWeb.Layouts.theme_toggle />
        <%= if @current_scope do %>
          <div class="dropdown dropdown-end">
            <div class="relative w-fit">
              <div tabindex="0" role="button" class="btn btn-ghost btn-circle avatar">
                <.animal_avatar
                  name={@current_scope.user.full_name}
                  seed={"user:#{@current_scope.user.id}"}
                  class={[
                    "size-10",
                    User.privileged?(@current_scope) &&
                      "ring-2 ring-base-content ring-offset-2 ring-offset-base-100"
                  ]}
                />
              </div>
              <span
                :if={User.privileged?(@current_scope)}
                id="navbar-role-badge"
                title={String.capitalize(@current_scope.user.role)}
                class="pointer-events-none absolute -right-0.5 -bottom-0.5 flex size-4 items-center justify-center rounded-full border-2 border-base-100 bg-base-content text-base-100"
              >
                <.icon name="hero-shield-check-mini" class="size-3" />
              </span>
              <%= if User.privileged?(@current_scope) && length(@pending_events) > 0 do %>
                <span class="absolute top-0 right-0 size-3 rounded-full bg-red-500 border-2 border-base-100">
                </span>
              <% end %>
            </div>
            <ul
              tabindex="0"
              class="menu menu-sm dropdown-content bg-base-100 rounded-box z-1 mt-3 w-60 flex-nowrap p-2 shadow [&>li]:w-full [&>li]:min-w-0"
            >
              <li class="menu-title border-b border-base-300">
                <span class="flex min-w-0 items-center gap-2">
                  <span class="min-w-0 truncate">{@current_scope.user.email}</span>
                  <span
                    :if={User.privileged?(@current_scope)}
                    class="ml-auto shrink-0 rounded-full border border-base-300 px-1.5 text-[10px] font-medium uppercase tracking-wide text-base-content/70"
                  >
                    {@current_scope.user.role}
                  </span>
                </span>
              </li>
              <li :if={!User.privileged?(@current_scope)}>
                <.link navigate={~p"/users/bookings"} class="flex items-center gap-2">
                  <.icon name="hero-calendar-days" class="size-4" /> My bookings
                </.link>
              </li>
              <li :if={User.privileged?(@current_scope)}>
                <.link href={~p"/users/notifications"} class="flex items-center gap-2">
                  <.icon
                    name={if length(@pending_events) > 0, do: "hero-bell-alert", else: "hero-bell"}
                    class={["size-4", length(@pending_events) > 0]}
                  /> Notifications
                  <span
                    :if={User.privileged?(@current_scope) && length(@pending_events) > 0}
                    class="badge badge-sm ml-auto border-base-300 bg-base-100"
                  >
                    {length(@pending_events)}
                  </span>
                </.link>
              </li>
              <li :if={User.privileged?(@current_scope)}>
                <.link navigate={~p"/calendar/import"} class="flex items-center gap-2">
                  <.icon name="hero-sparkles" class="size-4" /> Assistant
                </.link>
              </li>
              <li>
                <.link navigate={~p"/users/settings"} class="flex items-center gap-2">
                  <.icon name="hero-cog-6-tooth" class="size-4" /> Settings
                </.link>
              </li>
              <li>
                <.link href={~p"/users/log-out"} method="delete" class="flex items-center gap-2">
                  <.icon name="hero-arrow-right-start-on-rectangle" class="size-4" /> Log out
                </.link>
              </li>
            </ul>
          </div>
        <% else %>
          <.link navigate={~p"/users/register"} class="btn btn-ghost btn-sm">Register</.link>
          <.link navigate={~p"/users/log-in"} class="btn btn-primary btn-sm">Log in</.link>
        <% end %>
      </div>
    </div>
    """
  end

  def mount(_params, session, socket) do
    current_scope = Map.get(session, "current_scope")

    if connected?(socket) do
      Phoenix.PubSub.subscribe(SinghSabha.PubSub, "events")
      Phoenix.PubSub.subscribe(SinghSabha.PubSub, SinghSabha.LiveStreamPoller.topic())
    end

    socket =
      socket
      |> assign(:current_scope, current_scope)
      |> assign(:live?, SinghSabha.LiveStreamPoller.get_live_stream() != nil)
      |> load_pending_events()

    {:ok, socket}
  end

  def handle_info({:event_created, _event}, socket) do
    {:noreply, load_pending_events(socket)}
  end

  def handle_info({:event_updated, _event}, socket) do
    {:noreply, load_pending_events(socket)}
  end

  def handle_info({:event_deleted, _event}, socket) do
    {:noreply, load_pending_events(socket)}
  end

  def handle_info({:live_stream_updated, status}, socket) do
    {:noreply, assign(socket, :live?, status.live != nil)}
  end

  def handle_info({:put_flash, kind, message}, socket) do
    {:noreply, put_flash(socket, kind, message)}
  end

  defp load_pending_events(socket) do
    case User.privileged?(socket.assigns.current_scope) do
      true -> assign(socket, :pending_events, Events.list_events(:pending))
      false -> assign(socket, :pending_events, [])
    end
  end
end
