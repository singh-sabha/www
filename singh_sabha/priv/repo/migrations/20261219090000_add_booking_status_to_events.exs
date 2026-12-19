defmodule SinghSabha.Repo.Migrations.AddBookingStatusToEvents do
  use Ecto.Migration

  def up do
    alter table(:events) do
      add :status_token, :string
      add :denied_at, :utc_datetime
      add :denial_reason, :text
    end

    # Give existing guest bookings a link-safe token so their status page works.
    execute """
    UPDATE events
    SET status_token = replace(gen_random_uuid()::text, '-', '')
    WHERE registrant_email IS NOT NULL
    """

    create unique_index(:events, [:status_token])
  end

  def down do
    drop index(:events, [:status_token])

    alter table(:events) do
      remove :status_token
      remove :denied_at
      remove :denial_reason
    end
  end
end
