defmodule SinghSabha.Repo.Migrations.SwitchIdsToUuidv7 do
  use Ecto.Migration

  # Every table's integer id becomes a UUIDv7 built from the row's inserted_at,
  # so existing rows keep their order. Events keep their old integer id in
  # `old_id`, so links already sent out (calendar pages, Stripe checkouts)
  # still resolve.

  @tables ~w(users users_tokens event_types drafts events mailing_list albums photos)

  # {table, column, referenced table, nullable?, on delete}
  @foreign_keys [
    {"users_tokens", "user_id", "users", false, "CASCADE"},
    {"events", "type", "event_types", false, nil},
    {"events", "draft_id", "drafts", true, "SET NULL"},
    {"drafts", "event_id", "events", true, nil},
    {"photos", "album_id", "albums", false, "CASCADE"}
  ]

  def up do
    # PostgreSQL 16 has no uuidv7(): stamp the 48-bit millisecond time over a
    # random v4 and flip its version nibble from 4 to 7.
    execute """
    CREATE FUNCTION pg_temp.uuidv7(ts timestamptz) RETURNS uuid AS $$
      SELECT encode(
        set_bit(
          set_bit(
            overlay(uuid_send(gen_random_uuid())
                    PLACING substring(int8send(floor(extract(epoch FROM ts) * 1000)::bigint) FROM 3)
                    FROM 1 FOR 6),
            52, 1),
          53, 1),
        'hex')::uuid
    $$ LANGUAGE sql VOLATILE
    """

    for table <- @tables do
      execute "ALTER TABLE #{table} ADD COLUMN new_id uuid"
      execute "UPDATE #{table} SET new_id = pg_temp.uuidv7(inserted_at AT TIME ZONE 'UTC')"
    end

    for {table, column, ref, _null, _on_delete} <- @foreign_keys do
      execute "ALTER TABLE #{table} ADD COLUMN new_#{column} uuid"

      execute """
      UPDATE #{table} t SET new_#{column} = r.new_id
      FROM #{ref} r WHERE t.#{column} = r.id
      """

      execute "ALTER TABLE #{table} DROP CONSTRAINT #{table}_#{column}_fkey"
    end

    for {table, column, _ref, null?, _on_delete} <- @foreign_keys do
      execute "ALTER TABLE #{table} DROP COLUMN #{column}"
      execute "ALTER TABLE #{table} RENAME COLUMN new_#{column} TO #{column}"
      unless null?, do: execute("ALTER TABLE #{table} ALTER COLUMN #{column} SET NOT NULL")
    end

    for table <- @tables do
      execute "ALTER TABLE #{table} DROP CONSTRAINT #{table}_pkey"

      if table == "events" do
        execute "ALTER TABLE events RENAME COLUMN id TO old_id"
        execute "ALTER TABLE events ALTER COLUMN old_id DROP DEFAULT"
        execute "ALTER TABLE events ALTER COLUMN old_id DROP NOT NULL"
        execute "DROP SEQUENCE IF EXISTS events_id_seq"
      else
        execute "ALTER TABLE #{table} DROP COLUMN id"
      end

      execute "ALTER TABLE #{table} RENAME COLUMN new_id TO id"
      execute "ALTER TABLE #{table} ALTER COLUMN id SET NOT NULL"
      execute "ALTER TABLE #{table} ADD PRIMARY KEY (id)"
    end

    for {table, column, ref, _null, on_delete} <- @foreign_keys do
      on_delete = if on_delete, do: " ON DELETE #{on_delete}", else: ""

      execute """
      ALTER TABLE #{table} ADD CONSTRAINT #{table}_#{column}_fkey
      FOREIGN KEY (#{column}) REFERENCES #{ref}(id)#{on_delete}
      """
    end

    create index(:users_tokens, [:user_id])
    create index(:events, [:type])
    create index(:events, [:draft_id])
    create index(:drafts, [:event_id])
    create index(:photos, [:album_id, :position])
    create unique_index(:events, [:old_id])
  end

  def down do
    raise Ecto.MigrationError, "switching ids to UUIDv7 can't be undone; restore a backup instead"
  end
end
