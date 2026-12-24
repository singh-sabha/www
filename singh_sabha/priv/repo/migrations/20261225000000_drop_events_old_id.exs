defmodule SinghSabha.Repo.Migrations.DropEventsOldId do
  use Ecto.Migration

  def change do
    drop unique_index(:events, [:old_id])

    alter table(:events) do
      remove :old_id, :bigint
    end
  end
end
