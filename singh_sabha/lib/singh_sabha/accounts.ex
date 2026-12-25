defmodule SinghSabha.Accounts do
  @moduledoc """
  The Accounts context.
  """

  import Ecto.Query, warn: false
  alias SinghSabha.Repo

  alias SinghSabha.Accounts.{Scope, User, UserToken, UserNotifier}

  ## Database getters

  @doc """
  Returns the emails of confirmed staff (admins and mods), who review bookings.
  """
  def list_staff_emails do
    Repo.all(
      from u in User,
        where: u.role in ["admin", "mod"] and not is_nil(u.confirmed_at),
        select: u.email,
        order_by: u.email
    )
  end

  @doc """
  Gets a user by email.

  ## Examples

      iex> get_user_by_email("foo@example.com")
      %User{}

      iex> get_user_by_email("unknown@example.com")
      nil

  """
  def get_user_by_email(email) when is_binary(email) do
    Repo.get_by(User, email: email)
  end

  @doc """
  Gets a user by email and password.

  ## Examples

      iex> get_user_by_email_and_password("foo@example.com", "correct_password")
      %User{}

      iex> get_user_by_email_and_password("foo@example.com", "invalid_password")
      nil

  """
  def get_user_by_email_and_password(email, password)
      when is_binary(email) and is_binary(password) do
    user = Repo.get_by(User, email: email)
    if User.valid_password?(user, password), do: user
  end

  @doc """
  Gets a single user.

  Raises `Ecto.NoResultsError` if the User does not exist.

  ## Examples

      iex> get_user!(123)
      %User{}

      iex> get_user!(456)
      ** (Ecto.NoResultsError)

  """
  def get_user!(id), do: Repo.get!(User, id)

  ## User management (admins only)

  @users_topic "users"

  @doc "PubSub topic for role changes, broadcast as `{:user_role_changed, user}`."
  def users_topic, do: @users_topic

  @doc "Subscribes the caller to role changes."
  def subscribe_users, do: Phoenix.PubSub.subscribe(SinghSabha.PubSub, @users_topic)

  @doc """
  Lists users for an admin, newest first.

  ## Options

    * `:search` - matches name or email, case-insensitively
    * `:role` - `"user"`, `"mod"` or `"admin"`; anything else lists every role
    * `:limit` and `:offset` - for paging

  Non-admin scopes get an empty list.
  """
  def list_users(scope, opts \\ [])

  def list_users(%Scope{user: %User{role: "admin"}}, opts) do
    User
    |> search_users(opts[:search])
    |> filter_role(opts[:role])
    |> order_by([u], desc: u.inserted_at, desc: u.id)
    |> limit(^Keyword.get(opts, :limit, 25))
    |> offset(^Keyword.get(opts, :offset, 0))
    |> Repo.all()
  end

  def list_users(_scope, _opts), do: []

  @doc """
  Counts users matching `search`, per role, for an admin:
  `%{"all" => 3, "admin" => 1, "mod" => 0, "user" => 2}`.
  """
  def count_users_by_role(scope, search \\ nil)

  def count_users_by_role(%Scope{user: %User{role: "admin"}}, search) do
    counts =
      User
      |> search_users(search)
      |> group_by([u], u.role)
      |> select([u], {u.role, count(u.id)})
      |> Repo.all()
      |> Map.new()

    base = %{"admin" => 0, "mod" => 0, "user" => 0}
    counts = Map.merge(base, Map.take(counts, Map.keys(base)))
    Map.put(counts, "all", counts |> Map.values() |> Enum.sum())
  end

  def count_users_by_role(_scope, _search),
    do: %{"all" => 0, "admin" => 0, "mod" => 0, "user" => 0}

  defp search_users(query, search) when is_binary(search) do
    case String.trim(search) do
      "" ->
        query

      term ->
        pattern = "%" <> String.replace(term, ~r/[\\%_]/, "\\\\\\0") <> "%"
        where(query, [u], ilike(u.full_name, ^pattern) or ilike(u.email, ^pattern))
    end
  end

  defp search_users(query, _search), do: query

  defp filter_role(query, role) when role in ~w(user mod admin), do: where(query, role: ^role)
  defp filter_role(query, _role), do: query

  @doc """
  Changes `user`'s role on behalf of the admin in `scope`.

  The rules hold here, not only in the UI:

    * only admins can change roles (re-checked against the database, so a
      demoted admin's stale session can't keep doing it)
    * an admin can't change their own role
    * the last remaining admin can't be demoted

  Admin rows are locked for the check, so two admins demoting each other at
  the same moment can't leave the site without an admin. On success,
  `{:user_role_changed, user}` is broadcast on `users_topic/0`.

  Returns `{:ok, user}`, `{:error, reason}` with reason one of
  `:unauthorized`, `:self`, `:last_admin` or `:not_found`, or
  `{:error, changeset}` for an invalid role.
  """
  def change_user_role(%Scope{user: %User{id: actor_id}}, %User{id: user_id}, role) do
    result =
      Repo.transact(fn ->
        admin_ids =
          Repo.all(
            from u in User,
              where: u.role == "admin",
              order_by: u.id,
              select: u.id,
              lock: "FOR UPDATE"
          )

        target = Repo.one(from u in User, where: u.id == ^user_id, lock: "FOR UPDATE")

        cond do
          actor_id not in admin_ids -> {:error, :unauthorized}
          actor_id == user_id -> {:error, :self}
          is_nil(target) -> {:error, :not_found}
          last_admin?(target, role, admin_ids) -> {:error, :last_admin}
          true -> target |> User.role_changeset(%{role: role}) |> Repo.update()
        end
      end)

    with {:ok, user} <- result do
      Phoenix.PubSub.broadcast(SinghSabha.PubSub, @users_topic, {:user_role_changed, user})
      {:ok, user}
    end
  end

  def change_user_role(_scope, _user, _role), do: {:error, :unauthorized}

  defp last_admin?(%User{role: "admin"}, role, admin_ids) when role != "admin",
    do: length(admin_ids) <= 1

  defp last_admin?(_target, _role, _admin_ids), do: false

  ## User registration

  @doc """
  Registers a user.

  ## Examples

      iex> register_user(%{field: value})
      {:ok, %User{}}

      iex> register_user(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def register_user(attrs) do
    %User{}
    |> User.registration_changeset(attrs)
    |> Repo.insert()
  end

  ## Settings

  @doc """
  Checks whether the user is in sudo mode.

  The user is in sudo mode when the last authentication was done no further
  than 20 minutes ago. The limit can be given as second argument in minutes.
  """
  def sudo_mode?(user, minutes \\ -20)

  def sudo_mode?(%User{authenticated_at: ts}, minutes) when is_struct(ts, DateTime) do
    DateTime.after?(ts, DateTime.utc_now() |> DateTime.add(minutes, :minute))
  end

  def sudo_mode?(_user, _minutes), do: false

  @doc """
  Returns an `%Ecto.Changeset{}` for changing the user email.

  See `SinghSabha.Accounts.User.email_changeset/3` for a list of supported options.

  ## Examples

      iex> change_user_email(user)
      %Ecto.Changeset{data: %User{}}

  """
  def change_user_email(user, attrs \\ %{}, opts \\ []) do
    User.email_changeset(user, attrs, opts)
  end

  @doc """
  Updates the user email using the given token.

  If the token matches, the user email is updated and the token is deleted.
  """
  def update_user_email(user, token) do
    context = "change:#{user.email}"

    Repo.transact(fn ->
      with {:ok, query} <- UserToken.verify_change_email_token_query(token, context),
           %UserToken{sent_to: email} <- Repo.one(query),
           {:ok, user} <- Repo.update(User.email_changeset(user, %{email: email})),
           {_count, _result} <-
             Repo.delete_all(from(UserToken, where: [user_id: ^user.id, context: ^context])) do
        {:ok, user}
      else
        _ -> {:error, :transaction_aborted}
      end
    end)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for changing the user password.

  See `SinghSabha.Accounts.User.password_changeset/3` for a list of supported options.

  ## Examples

      iex> change_user_password(user)
      %Ecto.Changeset{data: %User{}}

  """
  def change_user_password(user, attrs \\ %{}, opts \\ []) do
    User.password_changeset(user, attrs, opts)
  end

  @doc """
  Updates the user password.

  Returns a tuple with the updated user, as well as a list of expired tokens.

  ## Examples

      iex> update_user_password(user, %{password: ...})
      {:ok, {%User{}, [...]}}

      iex> update_user_password(user, %{password: "too short"})
      {:error, %Ecto.Changeset{}}

  """
  def update_user_password(user, attrs) do
    user
    |> User.password_changeset(attrs)
    |> update_user_and_delete_all_tokens()
  end

  ## Session

  @doc """
  Generates a session token.
  """
  def generate_user_session_token(user) do
    {token, user_token} = UserToken.build_session_token(user)
    Repo.insert!(user_token)
    token
  end

  @doc """
  Gets the user with the given signed token.

  If the token is valid `{user, token_inserted_at}` is returned, otherwise `nil` is returned.
  """
  def get_user_by_session_token(token) do
    {:ok, query} = UserToken.verify_session_token_query(token)
    Repo.one(query)
  end

  @doc """
  Gets the user with the given magic link token.
  """
  def get_user_by_magic_link_token(token) do
    with {:ok, query} <- UserToken.verify_magic_link_token_query(token),
         {user, _token} <- Repo.one(query) do
      user
    else
      _ -> nil
    end
  end

  @doc """
  Logs the user in by magic link.

  There are three cases to consider:

  1. The user has already confirmed their email. They are logged in
     and the magic link is expired.

  2. The user has not confirmed their email and no password is set.
     In this case, the user gets confirmed, logged in, and all tokens -
     including session ones - are expired. In theory, no other tokens
     exist but we delete all of them for best security practices.

  3. The user has not confirmed their email but a password is set.
     This cannot happen in the default implementation but may be the
     source of security pitfalls. See the "Mixing magic link and password registration" section of
     `mix help phx.gen.auth`.
  """
  def login_user_by_magic_link(token) do
    {:ok, query} = UserToken.verify_magic_link_token_query(token)

    case Repo.one(query) do
      # Prevent session fixation attacks by disallowing magic links for unconfirmed users with password
      {%User{confirmed_at: nil, hashed_password: hash}, _token} when not is_nil(hash) ->
        raise """
        magic link log in is not allowed for unconfirmed users with a password set!

        This cannot happen with the default implementation, which indicates that you
        might have adapted the code to a different use case. Please make sure to read the
        "Mixing magic link and password registration" section of `mix help phx.gen.auth`.
        """

      {%User{confirmed_at: nil} = user, _token} ->
        user
        |> User.confirm_changeset()
        |> update_user_and_delete_all_tokens()

      {user, token} ->
        Repo.delete!(token)
        {:ok, {user, []}}

      nil ->
        {:error, :not_found}
    end
  end

  @doc ~S"""
  Delivers the update email instructions to the given user.

  ## Examples

      iex> deliver_user_update_email_instructions(user, current_email, &url(~p"/users/settings/confirm-email/#{&1}"))
      {:ok, %{to: ..., body: ...}}

  """
  def deliver_user_update_email_instructions(%User{} = user, current_email, update_email_url_fun)
      when is_function(update_email_url_fun, 1) do
    {encoded_token, user_token} = UserToken.build_email_token(user, "change:#{current_email}")

    Repo.insert!(user_token)
    UserNotifier.deliver_update_email_instructions(user, update_email_url_fun.(encoded_token))
  end

  @doc """
  Delivers the magic link login instructions to the given user.
  """
  def deliver_login_instructions(%User{} = user, magic_link_url_fun)
      when is_function(magic_link_url_fun, 1) do
    {encoded_token, user_token} = UserToken.build_email_token(user, "login")
    Repo.insert!(user_token)
    UserNotifier.deliver_login_instructions(user, magic_link_url_fun.(encoded_token))
  end

  @doc """
  Deletes the signed token with the given context.
  """
  def delete_user_session_token(token) do
    Repo.delete_all(from(UserToken, where: [token: ^token, context: "session"]))
    :ok
  end

  ## Token helper

  defp update_user_and_delete_all_tokens(changeset) do
    Repo.transact(fn ->
      with {:ok, user} <- Repo.update(changeset) do
        tokens_to_expire = Repo.all_by(UserToken, user_id: user.id)

        Repo.delete_all(from(t in UserToken, where: t.id in ^Enum.map(tokens_to_expire, & &1.id)))

        {:ok, {user, tokens_to_expire}}
      end
    end)
  end
end
