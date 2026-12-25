defmodule SinghSabha.Events do
  @moduledoc """
  The Events context.
  """

  import Ecto.Query, warn: false
  alias SinghSabha.Repo

  alias SinghSabhaWeb.Helpers.Timezone

  alias SinghSabha.Events.{Event, EventType}

  @doc """
  Returns the list of events.
  """
  def list_events(:all) do
    base_query()
    |> where([e], not is_nil(e.start) and not is_nil(e.end))
    |> Repo.all()
  end

  def list_events(:public) do
    base_query()
    |> where([e], not is_nil(e.start) and not is_nil(e.end))
    |> where([e], e.is_verified and e.is_deposit_paid and e.is_public)
    |> Repo.all()
    |> Enum.map(&%{&1 | registrant_email: nil, registrant_phone_number: nil})
  end

  # A signed-in user's own scheduled bookings, public or not. Uses the same
  # ownership rule as My bookings.
  def list_events({:owned_by, user}) do
    base_query()
    |> where([e], not is_nil(e.start) and not is_nil(e.end))
    |> where(^owned_by(user))
    |> Repo.all()
  end

  def list_events(:pending) do
    base_query()
    |> where([e], not is_nil(e.requested) and is_nil(e.start) and is_nil(e.end))
    |> order_by([e], e.requested)
    |> Repo.all()
  end

  # Approved bookings still waiting on their deposit, soonest first.
  def list_events(:awaiting_deposit) do
    yesterday = DateTime.add(DateTime.utc_now(), -1, :day)

    base_query()
    |> where([e], e.is_verified and not e.is_deposit_paid)
    |> where([e], not is_nil(e.start) and e.end >= ^yesterday)
    |> Repo.all()
    |> Enum.filter(&SinghSabha.Payments.deposit_required?/1)
  end

  @doc "Requests denied in the last `days` days, newest first."
  def list_denied_events(days \\ 30) do
    since = DateTime.add(DateTime.utc_now(), -days, :day)

    from(e in Event,
      where: not is_nil(e.denied_at) and e.denied_at >= ^since,
      order_by: [desc: e.denied_at],
      preload: [:event_type]
    )
    |> Repo.all()
  end

  # Set from the signed-in user, never from form params.
  defp put_creator(changeset, %SinghSabha.Accounts.User{id: id}),
    do: Ecto.Changeset.put_change(changeset, :user_id, id)

  defp put_creator(changeset, _user), do: changeset

  @doc """
  Events a user created or booked, newest first. Guest bookings made with the
  user's (confirmed) email before they signed in count as theirs too.
  """
  def list_user_events(%SinghSabha.Accounts.User{} = user) do
    from(e in Event,
      where: is_nil(e.draft_id),
      where: ^owned_by(user),
      order_by: [desc: e.inserted_at],
      preload: [:event_type, :anand_karaj_form]
    )
    |> Repo.all()
  end

  @doc "The phone number from the user's most recent booking, to prefill the next one."
  def last_phone_number(%SinghSabha.Accounts.User{} = user) do
    from(e in Event,
      where: ^owned_by(user),
      where: not is_nil(e.registrant_phone_number),
      order_by: [desc: e.inserted_at],
      limit: 1,
      select: e.registrant_phone_number
    )
    |> Repo.one()
  end

  @doc "Whether the booking belongs to the user, by the same rule as My bookings."
  def owned_by?(_event, nil), do: false

  def owned_by?(event, user) do
    event.user_id == user.id or
      (is_nil(event.user_id) and not is_nil(user.confirmed_at) and
         is_binary(event.registrant_email) and
         String.downcase(event.registrant_email) == String.downcase(user.email))
  end

  defp owned_by(user) do
    if user.confirmed_at do
      email = String.downcase(user.email)

      dynamic(
        [e],
        e.user_id == ^user.id or
          (is_nil(e.user_id) and fragment("lower(?)", e.registrant_email) == ^email)
      )
    else
      dynamic([e], e.user_id == ^user.id)
    end
  end

  defp base_query do
    from(e in Event,
      where: is_nil(e.draft_id) and is_nil(e.denied_at),
      order_by: e.start,
      preload: [:event_type, :anand_karaj_form]
    )
  end

  @doc """
  Returns the list of public events for the given week.
  """
  def list_events_between_dates(:public, start_date, end_date) do
    start_dt =
      start_date
      |> DateTime.new!(~T[00:00:00], Timezone.local())
      |> DateTime.shift_zone!("Etc/UTC")

    end_dt =
      end_date
      |> Date.add(1)
      |> DateTime.new!(~T[00:00:00], Timezone.local())
      |> DateTime.shift_zone!("Etc/UTC")

    from(e in Event,
      where:
        is_nil(e.denied_at) and
          e.is_verified and
          e.is_deposit_paid and
          e.is_public and
          e.start >= ^start_dt and
          e.start <= ^end_dt,
      order_by: e.start,
      preload: [:event_type]
    )
    |> Repo.all()
  end

  @doc """
  Gets a single event.

  Raises if the Event does not exist.
  """
  def get_event!(id) do
    Repo.get!(Event, id)
    |> Repo.preload(:event_type)
  end

  # A malformed id is "not found", not a crash.
  defp fetch_event(id) do
    case Ecto.UUID.cast(id) do
      {:ok, uuid} -> Repo.get(Event, uuid)
      :error -> nil
    end
  end

  @doc """
  Gets a guest booking by its status-page token, including denied ones.
  """
  def get_event_by_status_token(token) when is_binary(token) do
    Event
    |> Repo.get_by(status_token: token)
    |> Repo.preload([:event_type, :anand_karaj_form])
  end

  def get_event_by_status_token(_token), do: nil

  @doc """
  Denies a booking request with an optional reason shown to the requester.
  """
  def deny_event(%Event{} = event, reason) do
    event
    |> Event.deny_changeset(reason)
    |> Repo.update()
  end

  @doc """
  Gets a single event.
  """
  def get_event(id) do
    case fetch_event(id) do
      %Event{denied_at: nil} = event -> Repo.preload(event, [:event_type, :anand_karaj_form])
      _ -> nil
    end
  end

  @doc """
  Creates a event.
  """
  def create_event(attrs \\ %{}, user \\ nil) do
    case Event.changeset(%Event{}, attrs)
         |> put_creator(user)
         |> Repo.insert() do
      {:ok, event} -> {:ok, Repo.preload(event, :event_type)}
      {:error, changeset} -> {:error, changeset}
    end
  end

  @doc """
  Books an event.
  """
  def book_event(attrs \\ %{}, user \\ nil) do
    case Event.guest_changeset(%Event{}, attrs)
         |> validate_notice()
         |> put_creator(user)
         |> Repo.insert() do
      {:ok, event} -> {:ok, Repo.preload(event, :event_type)}
      {:error, changeset} -> {:error, changeset}
    end
  end

  @doc """
  Updates a event.
  """
  def update_event(%Event{} = event, attrs) do
    event
    |> Event.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a Event.
  """
  def delete_event(%Event{} = event) do
    SinghSabha.AnandKaraj.delete_files(event)
    Repo.delete(event)
  end

  @doc """
  Returns a data structure for tracking event changes.
  """
  def change_event(%Event{} = event, attrs \\ %{}) do
    Event.changeset(event, attrs)
  end

  @doc """
  Returns a data structure for tracking event changes.
  """
  def guest_change_event(%Event{} = event, attrs \\ %{}) do
    event |> Event.guest_changeset(attrs) |> validate_notice()
  end

  @anand_karaj_notice_days 28

  @doc """
  The first day a guest can ask for: tomorrow, or four weeks out for an Anand
  Karaj. Used for the date picker's `min` and the notice check.
  """
  def earliest_request_date(anand_karaj?) do
    today = DateTime.to_date(DateTime.now!(Timezone.local()))
    Date.add(today, if(anand_karaj?, do: @anand_karaj_notice_days, else: 1))
  end

  # Anand Karaj requests need at least four weeks' notice. Staff adding events
  # on the calendar aren't held to this.
  defp validate_notice(%{errors: errors} = changeset) when is_list(errors) do
    # One message at a time: a past date already says what's wrong.
    if Keyword.has_key?(errors, :requested), do: changeset, else: do_validate_notice(changeset)
  end

  defp do_validate_notice(changeset) do
    with type_id when not is_nil(type_id) <- Ecto.Changeset.get_field(changeset, :type),
         %EventType{display_name: "Anand Karaj"} <- get_event_type(type_id),
         %Date{} = date <- Ecto.Changeset.get_field(changeset, :requested),
         earliest = earliest_request_date(true),
         :lt <- Date.compare(date, earliest) do
      Ecto.Changeset.add_error(
        changeset,
        :requested,
        "Choose #{Calendar.strftime(earliest, "%B %-d, %Y")} or later."
      )
    else
      _ -> changeset
    end
  end

  @doc """
  Returns the list of event types.
  """
  def list_event_types(:all) do
    Repo.all(EventType)
  end

  def list_event_types(:public) do
    from(et in EventType,
      where: et.is_requestable == true
    )
    |> Repo.all()
  end

  @doc """
  Gets a single event_type.

  Raises if the Event type does not exist.
  """
  def get_event_type!(id) do
    Repo.get!(EventType, id)
  end

  @doc """
  Gets a single event_type.
  """
  def get_event_type(id) do
    case Ecto.UUID.cast(id) do
      {:ok, uuid} -> Repo.get(EventType, uuid)
      :error -> nil
    end
  end

  @doc """
  Creates an event type.
  """
  def create_event_type(attrs \\ %{}) do
    %EventType{}
    |> EventType.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a event_type.
  """
  def update_event_type(%EventType{} = event_type, attrs) do
    event_type
    |> EventType.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a EventType.
  """
  def delete_event_type(%EventType{} = event_type) do
    Repo.delete(event_type)
  end

  @doc """
  Returns a data structure for tracking event_type changes.
  """
  def change_event_type(%EventType{} = event_type, attrs \\ %{}) do
    EventType.changeset(event_type, attrs)
  end
end
