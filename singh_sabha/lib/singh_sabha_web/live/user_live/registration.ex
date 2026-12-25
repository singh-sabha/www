defmodule SinghSabhaWeb.UserLive.Registration do
  use SinghSabhaWeb, :live_view

  alias SinghSabha.{Accounts, Turnstile}
  alias SinghSabha.Accounts.User

  @impl true
  def render(assigns) do
    ~H"""
    <.auth_card title={if @sent_to, do: "Check your email", else: "Create an account"}>
      <:subtitle>
        {if @sent_to,
          do: "Open the link to confirm your account.",
          else: "Book events and follow your bookings."}
      </:subtitle>

      <.check_email :if={@sent_to} email={@sent_to}>
        No email? Check your spam folder.
      </.check_email>

      <.form
        :if={!@sent_to}
        for={@form}
        id="registration_form"
        phx-submit="save"
        phx-change="validate"
      >
        <.input
          field={@form[:full_name]}
          type="text"
          label="Full name"
          autocomplete="name"
          required
          phx-mounted={JS.focus()}
        />
        <.input
          field={@form[:email]}
          type="email"
          label="Email"
          autocomplete="username"
          required
        />
        <.turnstile id="registration-turnstile" action="signup" error={@turnstile_error} />
        <.button phx-disable-with="Creating account..." class="btn btn-primary mt-4 w-full">
          Create an account
        </.button>
        <p class="mt-3 text-center text-xs text-base-content/60">
          We'll email you a link to confirm your address.
        </p>
      </.form>

      <:footer>
        Already have an account?
        <.link navigate={~p"/users/log-in"} class="link font-medium text-base-content">Log in</.link>
      </:footer>
    </.auth_card>
    """
  end

  @impl true
  def mount(_params, _session, %{assigns: %{current_scope: %{user: user}}} = socket)
      when not is_nil(user) do
    {:ok, redirect(socket, to: SinghSabhaWeb.UserAuth.signed_in_path(socket))}
  end

  def mount(_params, _session, socket) do
    changeset = Accounts.change_user_email(%User{}, %{}, validate_unique: false)

    {:ok,
     socket
     |> assign(:page_title, "Register")
     |> assign(turnstile_error: nil, sent_to: nil)
     |> assign_form(changeset), temporary_assigns: [form: nil]}
  end

  @impl true
  def handle_event("save", %{"user" => user_params} = params, socket) do
    case Turnstile.verify_params(params) do
      :ok ->
        register(socket, user_params)

      {:error, message} ->
        changeset = Accounts.change_user_email(%User{}, user_params, validate_unique: false)

        {:noreply,
         socket
         |> assign(:turnstile_error, message)
         |> assign_form(changeset)
         |> push_event("turnstile:reset", %{})}
    end
  end

  def handle_event("resend", _params, socket) do
    if user = Accounts.get_user_by_email(socket.assigns.sent_to) do
      Accounts.deliver_login_instructions(user, &url(~p"/users/log-in/#{&1}"))
    end

    {:noreply,
     socket
     |> put_flash(:info, "We've sent another link.")
     |> assign_form(Accounts.change_user_email(%User{}, %{}, validate_unique: false))}
  end

  def handle_event("reset", _params, socket) do
    changeset = Accounts.change_user_email(%User{}, %{}, validate_unique: false)
    {:noreply, socket |> assign(:sent_to, nil) |> assign_form(changeset)}
  end

  def handle_event("validate", %{"user" => user_params}, socket) do
    changeset = Accounts.change_user_email(%User{}, user_params, validate_unique: false)
    {:noreply, assign_form(socket, Map.put(changeset, :action, :validate))}
  end

  defp register(socket, user_params) do
    case Accounts.register_user(user_params) do
      {:ok, user} ->
        {:ok, _} =
          Accounts.deliver_login_instructions(
            user,
            &url(~p"/users/log-in/#{&1}")
          )

        {:noreply, assign(socket, :sent_to, user.email)}

      {:error, %Ecto.Changeset{} = changeset} ->
        # The token was used up by the check above, so a retry needs a new one.
        {:noreply,
         socket
         |> assign(:turnstile_error, nil)
         |> assign_form(changeset)
         |> push_event("turnstile:reset", %{})}
    end
  end

  defp assign_form(socket, %Ecto.Changeset{} = changeset) do
    form = to_form(changeset, as: "user")
    assign(socket, form: form)
  end
end
