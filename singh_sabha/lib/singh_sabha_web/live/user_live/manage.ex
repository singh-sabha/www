defmodule SinghSabhaWeb.UserLive.Manage do
  use SinghSabhaWeb, :live_view

  alias SinghSabha.Accounts
  alias SinghSabha.Accounts.{Scope, User}
  alias SinghSabhaWeb.Helpers.Timezone

  # The live_session already requires a signed-in user; this narrows it to admins.
  on_mount {SinghSabhaWeb.UserAuth, :require_admin}

  @page_size 25

  @filters [
    {"all", "All"},
    {"admin", "Admins"},
    {"mod", "Mods"},
    {"user", "Users"}
  ]

  @roles ~w(user mod admin)

  @impl true
  def render(assigns) do
    assigns = assign(assigns, :filters, @filters)

    ~H"""
    <div class="mx-auto max-w-3xl space-y-6">
      <div class="space-y-1">
        <h1 class="text-3xl font-semibold tracking-tight">Users</h1>
        <p class="text-sm text-base-content/60">
          Everyone with an account. Mods review bookings; admins also manage roles.
        </p>
      </div>

      <.form for={@search_form} id="user-search" phx-change="search" phx-submit="search">
        <.input
          field={@search_form[:q]}
          type="search"
          placeholder="Search by name or email"
          autocomplete="off"
          phx-debounce="300"
          aria-label="Search users"
        />
      </.form>

      <nav
        id="role-filters"
        class="flex gap-1 overflow-x-auto overflow-y-hidden shadow-[inset_0_-1px_0_var(--color-base-300)]"
        aria-label="Filter by role"
      >
        <.link
          :for={{key, label} <- @filters}
          id={"role-filter-#{key}"}
          patch={manage_path(@search, key)}
          aria-current={@role == key && "page"}
          class={[
            "flex shrink-0 items-center gap-2 border-b-2 px-3 py-2.5 text-sm transition-colors",
            if(@role == key,
              do: "border-base-content font-medium text-base-content",
              else: "border-transparent text-base-content/60 hover:text-base-content"
            )
          ]}
        >
          {label}
          <span class="rounded-full bg-base-200 px-1.5 text-xs tabular-nums">{@counts[key]}</span>
        </.link>
      </nav>

      <ul
        id="users"
        phx-update="stream"
        class="divide-y divide-base-300 rounded-lg border border-base-300"
      >
        <li
          id="users-empty"
          class="hidden flex-col items-center justify-center gap-2 py-12 text-center only:flex"
        >
          <.icon name="hero-user-group" class="size-10 text-base-content/40" />
          <p class="text-sm text-base-content/60">No users match</p>
        </li>
        <li
          :for={{dom_id, user} <- @streams.users}
          id={dom_id}
          class="flex items-center gap-3 p-3 sm:gap-4 sm:p-4"
        >
          <.animal_avatar name={user.full_name} seed={"user:#{user.id}"} class="size-10 shrink-0" />

          <div class="min-w-0 flex-1 space-y-1">
            <p class="flex min-w-0 items-center gap-2">
              <span class="truncate font-medium">{user.full_name}</span>
              <span :if={self?(@current_scope, user)} class="shrink-0 text-xs text-base-content/50">
                (you)
              </span>
            </p>
            <p class="truncate text-sm text-base-content/60">{user.email}</p>
            <p class="flex flex-wrap items-center gap-x-2 gap-y-1 text-xs text-base-content/50">
              <.role_badge id={"role-badge-#{user.id}"} role={user.role} />
              <span>Joined {joined(user)}</span>
              <span
                :if={user.confirmed_at}
                id={"confirmed-#{user.id}"}
                class="inline-flex items-center gap-0.5"
              >
                <.icon name="hero-check-circle-mini" class="size-3.5" /> Confirmed
              </span>
              <span
                :if={!user.confirmed_at}
                id={"unconfirmed-#{user.id}"}
                class="inline-flex items-center gap-0.5"
              >
                <.icon name="hero-clock-mini" class="size-3.5" /> Unconfirmed
              </span>
            </p>
          </div>

          <div :if={!self?(@current_scope, user)} class="dropdown dropdown-end shrink-0">
            <div
              id={"role-menu-#{user.id}"}
              tabindex="0"
              role="button"
              class="btn btn-sm border-base-300"
              aria-label={"Change role for #{user.full_name}"}
            >
              <span class="sm:hidden">Role</span>
              <span class="hidden sm:inline">Change role</span>
              <.icon name="hero-chevron-down-mini" class="size-4" />
            </div>
            <ul
              tabindex="0"
              class="menu menu-sm dropdown-content z-10 mt-1 w-48 rounded-box border border-base-300 bg-base-100 p-1 shadow"
            >
              <li :for={role <- other_roles(user.role)}>
                <button
                  type="button"
                  id={"set-role-#{user.id}-#{role}"}
                  phx-click="change_role"
                  phx-value-id={user.id}
                  phx-value-role={role}
                  data-confirm={confirm_text(user, role)}
                >
                  <.icon name={role_icon(user.role, role)} class="size-4" />
                  {role_action(user.role, role)}
                </button>
              </li>
            </ul>
          </div>
        </li>
      </ul>

      <div :if={@has_more?} class="flex flex-col items-center gap-2">
        <button
          type="button"
          id="show-more"
          phx-click="show_more"
          phx-disable-with="Loading..."
          class="btn btn-sm border-base-300"
        >
          Show more
        </button>
        <p class="text-xs text-base-content/50">
          Showing {@loaded} of {@counts[@role]}
        </p>
      </div>
    </div>
    """
  end

  attr :id, :string, required: true
  attr :role, :string, required: true

  defp role_badge(assigns) do
    ~H"""
    <span
      id={@id}
      class={[
        "rounded-full px-1.5 text-[10px] font-medium uppercase tracking-wide",
        case @role do
          "admin" -> "bg-base-content text-base-100"
          "mod" -> "border border-base-content/40 text-base-content/80"
          _ -> "border border-base-300 text-base-content/60"
        end
      ]}
    >
      {@role}
    </span>
    """
  end

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: Accounts.subscribe_users()

    {:ok,
     socket
     |> assign(:page_title, "Users")
     |> assign(search: "", role: "all", loaded: 0)
     |> stream_configure(:users, dom_id: &"users-#{&1.id}")
     |> stream(:users, [])}
  end

  @impl true
  def handle_params(params, _url, socket) do
    search = params |> Map.get("q", "") |> to_string() |> String.trim()
    role = if params["role"] in @roles, do: params["role"], else: "all"

    {:noreply,
     socket
     |> assign(search: search, role: role)
     |> assign(:search_form, to_form(%{"q" => search}))
     |> load_users(@page_size)}
  end

  @impl true
  def handle_event("search", %{"q" => q}, socket) do
    {:noreply, push_patch(socket, to: manage_path(q, socket.assigns.role), replace: true)}
  end

  def handle_event("show_more", _params, socket) do
    %{current_scope: scope, search: search, role: role, loaded: loaded} = socket.assigns

    users =
      Accounts.list_users(scope, search: search, role: role, limit: @page_size, offset: loaded)

    {:noreply,
     socket
     |> stream(:users, users)
     |> assign(:loaded, loaded + length(users))
     |> assign_has_more()}
  end

  def handle_event("change_role", %{"id" => id, "role" => role}, socket) do
    # change_user_role/3 re-reads the user under a lock, so the id is all it needs.
    case Accounts.change_user_role(socket.assigns.current_scope, %User{id: id}, role) do
      {:ok, user} ->
        # The list refreshes from the PubSub broadcast, like on every other admin's page.
        {:noreply, put_flash(socket, :success, "#{user.full_name} is now #{article(user.role)}.")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, error_text(reason))}
    end
  end

  @impl true
  def handle_info({:user_role_changed, %User{} = user}, socket) do
    %Scope{user: me} = socket.assigns.current_scope

    cond do
      user.id == me.id and user.role != "admin" ->
        {:noreply,
         socket
         |> put_flash(:error, "Your role changed, so you can no longer manage users.")
         |> push_navigate(to: ~p"/calendar")}

      true ->
        {:noreply, load_users(socket, max(socket.assigns.loaded, @page_size))}
    end
  end

  defp load_users(socket, limit) do
    %{current_scope: scope, search: search, role: role} = socket.assigns
    users = Accounts.list_users(scope, search: search, role: role, limit: limit)

    socket
    |> assign(:counts, Accounts.count_users_by_role(scope, search))
    |> assign(:loaded, length(users))
    |> stream(:users, users, reset: true)
    |> assign_has_more()
  end

  defp assign_has_more(socket) do
    %{counts: counts, role: role, loaded: loaded} = socket.assigns
    assign(socket, :has_more?, loaded < counts[role])
  end

  defp manage_path(search, role) do
    params =
      [q: String.trim(search || ""), role: role]
      |> Enum.reject(fn {_k, v} -> v in ["", "all"] end)

    if params == [], do: ~p"/users/manage", else: ~p"/users/manage?#{params}"
  end

  defp self?(%Scope{user: %User{id: id}}, %User{id: id}), do: true
  defp self?(_scope, _user), do: false

  defp joined(%User{inserted_at: inserted_at}),
    do: inserted_at |> Timezone.utc_to_local() |> Calendar.strftime("%b %-d, %Y")

  defp other_roles(current), do: Enum.reject(~w(admin mod user), &(&1 == current))

  defp rank("user"), do: 0
  defp rank("mod"), do: 1
  defp rank("admin"), do: 2

  defp role_action(current, role) do
    if rank(role) > rank(current), do: "Promote to #{role}", else: "Demote to #{role}"
  end

  defp role_icon(current, role) do
    if rank(role) > rank(current), do: "hero-arrow-up-circle", else: "hero-arrow-down-circle"
  end

  defp confirm_text(user, role),
    do: "Change #{user.full_name}'s role from #{user.role} to #{role}?"

  defp article("admin"), do: "an admin"
  defp article("mod"), do: "a mod"
  defp article(_), do: "a user"

  defp error_text(:self), do: "You can't change your own role."
  defp error_text(:last_admin), do: "The last admin can't be demoted."
  defp error_text(:not_found), do: "That user no longer exists."
  defp error_text(:unauthorized), do: "You are not authorized to change roles."
  defp error_text(%Ecto.Changeset{}), do: "That isn't a valid role."
end
