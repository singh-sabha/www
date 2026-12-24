defmodule SinghSabha.AnandKaraj.FormEvent do
  @moduledoc """
  One step in an Anand Karaj booking form's history: an upload, a request for a
  new copy, completion, or a reminder. Files aren't kept, only what happened.
  """
  use SinghSabha.Schema

  @actions ~w(uploaded attached returned completed reminded overdue)

  schema "anand_karaj_form_events" do
    belongs_to :event, SinghSabha.Events.Event
    belongs_to :actor, SinghSabha.Accounts.User
    field :action, :string
    field :note, :string
    field :page_count, :integer

    timestamps(type: :utc_datetime, updated_at: false)
  end

  def actions, do: @actions
end
