defmodule SinghSabha.Repo.Migrations.CreateGallery do
  use Ecto.Migration

  def change do
    create table(:albums) do
      add :title, :string, null: false
      add :description, :text
      add :position, :integer, null: false, default: 0

      timestamps(type: :utc_datetime)
    end

    create table(:photos) do
      add :album_id, references(:albums, on_delete: :delete_all), null: false
      add :key, :string, null: false
      add :thumb_key, :string, null: false
      add :caption, :string
      add :position, :integer, null: false, default: 0

      timestamps(type: :utc_datetime)
    end

    create index(:photos, [:album_id, :position])
    create unique_index(:photos, [:key])
  end
end
