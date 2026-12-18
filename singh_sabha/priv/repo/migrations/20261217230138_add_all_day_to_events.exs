defmodule SinghSabha.Repo.Migrations.AddAllDayToEvents do
  use Ecto.Migration

  def change do
    alter table(:events) do
      add :all_day, :boolean, null: false, default: false
    end
  end
end
