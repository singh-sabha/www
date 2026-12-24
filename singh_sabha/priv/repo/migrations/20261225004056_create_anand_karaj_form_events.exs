defmodule SinghSabha.Repo.Migrations.CreateAnandKarajFormEvents do
  use Ecto.Migration

  def change do
    create table(:anand_karaj_form_events, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :event_id, references(:events, type: :uuid, on_delete: :delete_all), null: false
      add :action, :string, null: false
      add :actor_id, references(:users, type: :uuid, on_delete: :nilify_all)
      add :note, :text
      add :page_count, :integer

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create index(:anand_karaj_form_events, [:event_id, :inserted_at])
  end
end
