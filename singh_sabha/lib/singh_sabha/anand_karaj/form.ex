defmodule SinghSabha.AnandKaraj.Form do
  @moduledoc """
  The signed Anand Karaj booking form and ID copies for a booking. File fields
  hold private storage keys, never served publicly.
  """
  use SinghSabha.Schema
  import Ecto.Changeset

  schema "anand_karaj_forms" do
    field :form_keys, {:array, :string}, default: []
    field :bride_id_key, :string
    field :groom_id_key, :string
    field :uploaded_at, :utc_datetime
    field :completed_at, :utc_datetime
    # Why staff asked for a new copy; shown to the family until they re-upload.
    field :changes_note, :string

    belongs_to :event, SinghSabha.Events.Event
    belongs_to :uploaded_by, SinghSabha.Accounts.User
    belongs_to :completed_by, SinghSabha.Accounts.User

    timestamps(type: :utc_datetime)
  end

  @doc "Staff's reason for asking the family for a new copy."
  def return_changeset(form, attrs) do
    form
    |> cast(attrs, [:changes_note])
    |> update_change(:changes_note, &String.trim/1)
    |> validate_required(:changes_note, message: "Tell the family what needs fixing")
    |> validate_length(:changes_note, max: 1000)
  end
end
