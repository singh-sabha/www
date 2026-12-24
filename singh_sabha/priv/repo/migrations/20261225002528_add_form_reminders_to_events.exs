defmodule SinghSabha.Repo.Migrations.AddFormRemindersToEvents do
  use Ecto.Migration

  def up do
    alter table(:events) do
      add :approved_at, :utc_datetime
      add :form_reminded_at, :utc_datetime
      add :form_overdue_at, :utc_datetime
    end

    flush()

    # Best guess for bookings approved before this column existed.
    execute "UPDATE events SET approved_at = updated_at WHERE is_verified"
  end

  def down do
    alter table(:events) do
      remove :approved_at
      remove :form_reminded_at
      remove :form_overdue_at
    end
  end
end
