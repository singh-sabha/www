defmodule SinghSabha.Events.Event do
  use SinghSabha.Schema
  import Ecto.Changeset

  alias SinghSabhaWeb.Helpers.Timezone

  schema "events" do
    field :registrant_full_name, :string
    field :registrant_email, :string
    field :registrant_phone_number, :string
    field :start, :utc_datetime
    field :end, :utc_datetime
    field :requested, :date
    field :occasion, :string
    field :note, :string
    field :is_verified, :boolean, default: false
    field :is_public, :boolean, default: false
    field :is_deposit_paid, :boolean, default: false
    field :all_day, :boolean, default: false
    field :status_token, :string
    field :denied_at, :utc_datetime
    field :denial_reason, :string
    field :approved_at, :utc_datetime
    field :form_reminded_at, :utc_datetime
    field :form_overdue_at, :utc_datetime

    belongs_to :event_type, SinghSabha.Events.EventType, foreign_key: :type
    belongs_to :draft, SinghSabha.Drafts.Draft
    # Who created it: the account that booked it, or the staff member who added it.
    belongs_to :user, SinghSabha.Accounts.User
    has_one :anand_karaj_form, SinghSabha.AnandKaraj.Form

    timestamps()
  end

  def changeset(event, attrs) do
    event
    |> cast(attrs, [
      :draft_id,
      :type,
      :start,
      :end,
      :all_day,
      :occasion,
      :note,
      :is_verified,
      :is_public,
      :is_deposit_paid,
      :approved_at
    ])
    |> validate_required([:type, :start, :end, :occasion])
    |> validate_event_period()
    |> validate_length(:occasion, min: 2, max: 255)
    |> validate_length(:note, max: 1000)
    |> foreign_key_constraint(:type)
  end

  @doc "Marks a booking request as denied, keeping it for the requester's status page."
  def deny_changeset(event, reason) do
    event
    |> change(denied_at: DateTime.utc_now(:second), denial_reason: blank_to_nil(reason))
    |> validate_length(:denial_reason, max: 1000)
  end

  defp blank_to_nil(value) when is_binary(value) do
    case String.trim(value) do
      "" -> nil
      trimmed -> trimmed
    end
  end

  defp blank_to_nil(_value), do: nil

  # Guests get an unguessable token for /bookings/:token instead of a login.
  defp put_status_token(changeset) do
    if get_field(changeset, :status_token) do
      changeset
    else
      put_change(
        changeset,
        :status_token,
        Base.url_encode64(:crypto.strong_rand_bytes(18), padding: false)
      )
    end
  end

  def guest_changeset(event, attrs) do
    event
    |> cast(attrs, [
      :registrant_full_name,
      :registrant_email,
      :registrant_phone_number,
      :type,
      :requested,
      :occasion,
      :note,
      :is_verified,
      :is_public,
      :is_deposit_paid
    ])
    |> put_status_token()
    |> update_change(:registrant_phone_number, &normalize_phone/1)
    |> validate_required([:type, :requested, :occasion])
    |> validate_future_event()
    |> validate_phone_number()
    |> validate_email()
    |> validate_full_name()
    |> validate_length(:occasion, min: 2, max: 255)
    |> validate_length(:note, max: 1000)
    |> foreign_key_constraint(:type)
  end

  # Accept "+1 (250) 475-2280" style input; store digits only.
  defp normalize_phone(phone) when is_binary(phone),
    do: String.replace(phone, ~r/[\s\-\(\)\+\.]/, "")

  defp normalize_phone(phone), do: phone

  def validate_future_event(changeset) do
    requested_date = get_field(changeset, :requested)

    if is_nil(requested_date) do
      changeset
    else
      now = DateTime.now!(Timezone.local())
      today = DateTime.to_date(now)

      if Date.compare(requested_date, today) != :gt do
        add_error(changeset, :requested, "Choose a date after today.")
      else
        changeset
      end
    end
  end

  def validate_event_period(changeset) do
    start_time = get_field(changeset, :start)
    end_time = get_field(changeset, :end)

    all_day? = get_field(changeset, :all_day)

    cond do
      is_nil(start_time) or is_nil(end_time) ->
        changeset

      # All-day events span whole days, so ending on the start day is fine.
      all_day? and DateTime.compare(end_time, start_time) == :lt ->
        add_error(changeset, :end, "must be on or after the start date")

      not all_day? and DateTime.compare(end_time, start_time) != :gt ->
        add_error(changeset, :end, "must be after the start time")

      true ->
        changeset
    end
  end

  def validate_phone_number(changeset) do
    phone = get_change(changeset, :registrant_phone_number)

    if phone && phone != "" do
      changeset
      |> validate_format(:registrant_phone_number, ~r/^\d+$/, message: "must contain only digits")
      |> validate_length(:registrant_phone_number, min: 10, max: 15)
    else
      changeset
    end
  end

  def validate_email(changeset) do
    email = get_change(changeset, :registrant_email)

    if email && email != "" do
      changeset
      |> validate_format(:registrant_email, ~r/^[^\s]+@[^\s]+$/, message: "must be a valid email")
      |> validate_length(:registrant_email, max: 160)
    else
      changeset
    end
  end

  def validate_full_name(changeset) do
    name = get_change(changeset, :registrant_full_name)

    if name && name != "" do
      changeset
      |> validate_length(:registrant_full_name, min: 2, max: 100)
      |> validate_format(:registrant_full_name, ~r/^[a-zA-Z\s\-'\.]+$/,
        message: "must contain only letters, spaces, hyphens, apostrophes, and periods"
      )
    else
      changeset
    end
  end
end
