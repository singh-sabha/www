defmodule SinghSabha.Gallery.Album do
  use SinghSabha.Schema
  import Ecto.Changeset

  schema "albums" do
    field :title, :string
    field :description, :string
    field :position, :integer, default: 0

    has_many :photos, SinghSabha.Gallery.Photo, preload_order: [asc: :position, asc: :id]

    timestamps(type: :utc_datetime)
  end

  def changeset(album, attrs) do
    album
    |> cast(attrs, [:title, :description])
    |> update_change(:title, &(&1 && String.trim(&1)))
    |> validate_required([:title])
    |> validate_length(:title, max: 120)
    |> validate_length(:description, max: 1000)
  end
end
