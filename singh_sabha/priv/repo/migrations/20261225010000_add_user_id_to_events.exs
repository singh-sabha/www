defmodule SinghSabha.Repo.Migrations.AddUserIdToEvents do
  use Ecto.Migration

  def up do
    alter table(:events) do
      add :user_id, references(:users, type: :uuid, on_delete: :nilify_all)
    end

    create index(:events, [:user_id])

    # Earlier bookings belong to the confirmed account with the same email.
    execute """
    UPDATE events e SET user_id = u.id
    FROM users u
    WHERE u.confirmed_at IS NOT NULL
      AND lower(e.registrant_email) = lower(u.email::text)
    """
  end

  def down do
    drop index(:events, [:user_id])

    alter table(:events) do
      remove :user_id
    end
  end
end
