defmodule SinghSabha.Repo.Migrations.CreateAnandKarajForms do
  use Ecto.Migration

  def change do
    create table(:anand_karaj_forms, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :event_id, references(:events, type: :uuid, on_delete: :delete_all), null: false
      add :form_keys, {:array, :string}, null: false, default: []
      add :bride_id_key, :string
      add :groom_id_key, :string
      add :uploaded_at, :utc_datetime
      add :uploaded_by_id, references(:users, type: :uuid, on_delete: :nilify_all)
      add :completed_at, :utc_datetime
      add :completed_by_id, references(:users, type: :uuid, on_delete: :nilify_all)
      add :changes_note, :text

      timestamps(type: :utc_datetime)
    end

    create unique_index(:anand_karaj_forms, [:event_id])
  end
end
