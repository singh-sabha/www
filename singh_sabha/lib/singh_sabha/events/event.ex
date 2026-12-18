defmodule SinghSabha.Events.Event do
  use Ecto.Schema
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

    belongs_to :event_type, SinghSabha.Events.EventType, foreign_key: :type
    belongs_to :draft, SinghSabha.Drafts.Draft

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
      :is_deposit_paid
    ])
    |> validate_required([:type, :start, :end, :occasion])
    |> validate_event_period()
    |> validate_length(:occasion, min: 2, max: 255)
    |> validate_length(:note, max: 1000)
    |> foreign_key_constraint(:type)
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
        add_error(changeset, :requested, "must be in the future")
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
