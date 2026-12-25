defmodule SinghSabhaWeb.UserLive.Login do
  use SinghSabhaWeb, :live_view

  alias SinghSabha.Accounts

  @impl true
  def render(assigns) do
    ~H"""
    <.auth_card title={
      cond do
        @sent_to -> "Check your email"
        @current_scope -> "Confirm it's you"
        true -> "Log in"
      end
    }>
      <:subtitle>
        {cond do
          @sent_to -> "Open the link to log in."
          @current_scope -> "Log in again before changing sensitive account settings."
          @password? -> "Enter your email and password."
          true -> "We'll email you a link to log in."
        end}
      </:subtitle>

      <div
        :if={local_mail_adapter?()}
        class="mb-5 flex gap-2 rounded-lg bg-base-200 p-3 text-xs text-base-content/70"
      >
        <.icon name="hero-information-circle" class="size-4 shrink-0" />
        <p>
          Dev mode: emails go to <.link href="/dev/mailbox" class="link">the local mailbox</.link>.
        </p>
      </div>

      <.check_email :if={@sent_to} email={@sent_to}>
        No email? Check your spam folder. We only send a link if there's an account for this address.
      </.check_email>

      <div :if={!@sent_to}>
        <.form
          :let={f}
          for={@form}
          id="login_form_magic"
          action={~p"/users/log-in"}
          phx-submit="submit_magic"
          phx-change="update_email"
          class={@password? && "hidden"}
        >
          <.input
            readonly={!!@current_scope}
            field={f[:email]}
            type="email"
            label="Email"
            autocomplete="email"
            required
            phx-mounted={JS.focus()}
          />
          <.button class="btn btn-primary mt-2 w-full">
            Log in with email <.icon name="hero-arrow-right" class="size-4" />
          </.button>
        </.form>

        <.form
          :let={f}
          for={@form}
          id="login_form_password"
          action={~p"/users/log-in"}
          phx-submit="submit_password"
          phx-change="update_email"
          phx-trigger-action={@trigger_submit}
          class={!@password? && "hidden"}
        >
          <.input
            readonly={!!@current_scope}
            field={f[:email]}
            type="email"
            label="Email"
            autocomplete="email"
            required
          />
          <.input
            field={@form[:password]}
            type="password"
            label="Password"
            autocomplete="current-password"
          />
          <label class="mb-4 flex items-center gap-2 text-sm">
            <input type="hidden" name={@form[:remember_me].name} value="false" />
            <input
              type="checkbox"
              name={@form[:remember_me].name}
              value="true"
              checked
              class="checkbox checkbox-sm"
            /> Keep me logged in on this device
          </label>
          <.button class="btn btn-primary w-full">
            Log in <.icon name="hero-arrow-right" class="size-4" />
          </.button>
        </.form>

        <button
          :if={!@current_scope}
          type="button"
          phx-click="set_mode"
          phx-value-password={to_string(!@password?)}
          class="mt-4 w-full text-center text-sm text-base-content/70 hover:text-base-content hover:underline"
        >
          {if @password?,
            do: "Forgot your password? Email me a link instead",
            else: "Use a password instead"}
        </button>
      </div>

      <:footer :if={!@current_scope}>
        New here?
        <.link navigate={~p"/users/register"} class="link font-medium text-base-content">
          Register
        </.link>
      </:footer>
    </.auth_card>
    """
  end

  @impl true
  def mount(_params, _session, socket) do
    email =
      Phoenix.Flash.get(socket.assigns.flash, :email) ||
        get_in(socket.assigns, [:current_scope, Access.key(:user), Access.key(:email)])

    form = to_form(%{"email" => email}, as: "user")

    {:ok,
     socket
     |> assign(:page_title, "Login")
     |> assign(form: form, trigger_submit: false, password?: false, sent_to: nil)}
  end

  @impl true
  def handle_event("set_mode", %{"password" => password}, socket) do
    {:noreply, assign(socket, :password?, password == "true")}
  end

  # Both forms share one email, so switching modes never asks for it twice.
  def handle_event("update_email", %{"user" => %{"email" => email}}, socket) do
    {:noreply, assign(socket, :form, to_form(%{"email" => email}, as: "user"))}
  end

  def handle_event("submit_password", _params, socket) do
    {:noreply, assign(socket, :trigger_submit, true)}
  end

  def handle_event("submit_magic", %{"user" => %{"email" => email}}, socket) do
    send_link(email)
    {:noreply, assign(socket, :sent_to, email)}
  end

  def handle_event("resend", _params, socket) do
    send_link(socket.assigns.sent_to)
    {:noreply, put_flash(socket, :info, "We've sent another link.")}
  end

  def handle_event("reset", _params, socket) do
    {:noreply, assign(socket, sent_to: nil, form: to_form(%{"email" => nil}, as: "user"))}
  end

  # Says the same thing whether or not the account exists, so the page never
  # reveals who has one.
  defp send_link(email) do
    if user = Accounts.get_user_by_email(email) do
      Accounts.deliver_login_instructions(user, &url(~p"/users/log-in/#{&1}"))
    end
  end

  defp local_mail_adapter? do
    Application.get_env(:singh_sabha, SinghSabha.Mailer)[:adapter] == Swoosh.Adapters.Local
  end
end
