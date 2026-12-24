defmodule SinghSabha.Gallery.Photo do
  use SinghSabha.Schema
  import Ecto.Changeset

  schema "photos" do
    field :key, :string
    field :thumb_key, :string
    field :caption, :string
    field :position, :integer, default: 0

    belongs_to :album, SinghSabha.Gallery.Album

    timestamps(type: :utc_datetime)
  end

  @doc "Caption edits by staff. Storage keys and album are set by the server."
  def caption_changeset(photo, attrs) do
    photo
    |> cast(attrs, [:caption])
    |> update_change(:caption, &blank_to_nil/1)
    |> validate_length(:caption, max: 200)
  end

  defp blank_to_nil(nil), do: nil

  defp blank_to_nil(value) do
    case String.trim(value) do
      "" -> nil
      trimmed -> trimmed
    end
  end
end
