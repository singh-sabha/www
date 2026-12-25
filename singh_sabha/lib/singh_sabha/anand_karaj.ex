defmodule SinghSabha.AnandKaraj do
  @moduledoc """
  The Anand Karaj booking form. Once staff approve an Anand Karaj date, the
  family uploads the signed booking form and ID copies (or staff attach paper
  copies), staff mark it complete, and only then can the deposit be paid.
  """
  import Ecto.Query, warn: false

  alias Ecto.Changeset
  alias SinghSabha.{Repo, Storage, UUIDv7}
  alias SinghSabha.AnandKaraj.{Form, FormEvent}
  alias SinghSabha.Events.Event

  @pdf "/documents/anand_karaj_booking.pdf"

  @doc "The blank booking form to download."
  def pdf_path, do: @pdf

  @doc "Whether this booking needs the Anand Karaj form."
  def applies?(%{event_type: %{display_name: "Anand Karaj"}}), do: true
  def applies?(_event), do: false

  @doc """
  Where an approved Anand Karaj booking's form stands: `:upload` (waiting on
  the family), `:review` (uploaded, waiting on staff) or `:complete`. `nil`
  when the booking doesn't need one: not approved yet, or already paid without
  one (bookings paid before the online form existed).
  """
  def stage(event) do
    form = form(event)

    cond do
      not (applies?(event) and event.is_verified and is_nil(event.denied_at)) -> nil
      form && form.completed_at -> :complete
      form && form.uploaded_at -> :review
      event.is_deposit_paid -> nil
      true -> :upload
    end
  end

  @doc "Approved and still waiting on the form, so the deposit can't be paid yet."
  def form_due?(event), do: stage(event) in [:upload, :review]

  @doc "The booking's form record, if any."
  def form(%{anand_karaj_form: %Form{} = form}), do: form
  def form(_event), do: nil

  @doc """
  Stores the signed form and ID copies for a booking.

  `files` is `%{form: [file, ...], bride: file, groom: file}` where each file is
  `{binary, content_type, extension}`. A staff `user` attaching paper copies
  also marks the form complete. A re-upload replaces the previous files.
  """
  def upload(%Event{} = event, files, user \\ nil) do
    prefix = "anand-karaj/#{event.id}/#{UUIDv7.generate()}"
    now = DateTime.utc_now(:second)

    form_files =
      for {{body, type, ext}, i} <- Enum.with_index(files.form, 1),
          do: {"#{prefix}/signed-form-#{i}#{ext}", body, type}

    id_file = fn {body, type, ext}, who -> {"#{prefix}/#{who}-id#{ext}", body, type} end
    bride = id_file.(files.bride, "bride")
    groom = id_file.(files.groom, "groom")
    stored = form_files ++ [bride, groom]

    with :ok <- put_all(stored) do
      previous = Repo.get_by(Form, event_id: event.id)

      result =
        (previous || %Form{event_id: event.id})
        |> Changeset.change(%{
          form_keys: Enum.map(form_files, &elem(&1, 0)),
          bride_id_key: elem(bride, 0),
          groom_id_key: elem(groom, 0),
          uploaded_at: now,
          uploaded_by_id: user && user.id,
          completed_at: user && now,
          completed_by_id: user && user.id,
          changes_note: nil
        })
        |> Repo.insert_or_update()

      case result do
        {:ok, form} ->
          if previous, do: delete_keys(file_keys(previous))

          log(event.id, if(user, do: "attached", else: "uploaded"),
            actor: user,
            page_count: length(form_files)
          )

          {:ok, form}

        error ->
          delete_keys(Enum.map(stored, &elem(&1, 0)))
          error
      end
    else
      _ -> {:error, :storage}
    end
  end

  @doc "Staff confirm the signed form and IDs are in order."
  def complete(%Form{} = form, user) do
    with {:ok, form} <-
           form
           |> Changeset.change(%{
             completed_at: DateTime.utc_now(:second),
             completed_by_id: user.id
           })
           |> Repo.update() do
      log(form.event_id, "completed", actor: user)
      {:ok, form}
    end
  end

  @doc "Staff ask the family for a new copy, saying why. The old files are deleted."
  def request_new_copy(%Form{} = form, attrs, user \\ nil) do
    changeset =
      form
      |> Form.return_changeset(attrs)
      |> Changeset.change(%{
        form_keys: [],
        bride_id_key: nil,
        groom_id_key: nil,
        uploaded_at: nil,
        uploaded_by_id: nil,
        completed_at: nil,
        completed_by_id: nil
      })

    with {:ok, updated} <- Repo.update(changeset) do
      delete_keys(file_keys(form))

      log(form.event_id, "returned", actor: user, note: updated.changes_note)

      # The family gets a fresh week before the next reminder.
      Repo.update_all(from(e in Event, where: e.id == ^form.event_id),
        set: [form_reminded_at: nil, form_overdue_at: nil]
      )

      {:ok, updated}
    end
  end

  @doc "What's happened to a booking's form, oldest first, for staff."
  def history(%{id: event_id}) do
    Repo.all(
      from h in FormEvent,
        where: h.event_id == ^event_id,
        order_by: [asc: h.inserted_at, asc: h.id],
        preload: :actor
    )
  end

  defp log(event_id, action, opts \\ [])
       when action in ~w(uploaded attached returned completed reminded overdue) do
    actor = Keyword.get(opts, :actor)

    Repo.insert!(%FormEvent{
      event_id: event_id,
      action: action,
      actor_id: actor && actor.id,
      note: Keyword.get(opts, :note),
      page_count: Keyword.get(opts, :page_count)
    })
  end

  @reminder_after_days 7
  # Staff hear about it a week after the family's reminder, never the same day.
  @overdue_after_reminder_days 7

  @doc """
  Chases forms that haven't arrived: emails the family a reminder a week after
  approval (or after staff asked for a new copy), and tells staff a week after
  that so they can follow up or release the date. Each is sent once.
  """
  def send_form_reminders(now \\ DateTime.utc_now(:second)) do
    events =
      Repo.all(
        from e in Event,
          join: t in assoc(e, :event_type),
          left_join: f in assoc(e, :anand_karaj_form),
          where:
            t.display_name == "Anand Karaj" and e.is_verified and is_nil(e.denied_at) and
              not e.is_deposit_paid and e.start > ^now and
              (is_nil(f.id) or is_nil(f.uploaded_at)) and
              (is_nil(e.form_reminded_at) or is_nil(e.form_overdue_at)),
          preload: [event_type: t, anand_karaj_form: f]
      )

    Enum.reduce(events, %{reminded: 0, overdue: 0}, fn event, acc ->
      days = if since = waiting_since(event), do: DateTime.diff(now, since, :day), else: 0

      acc
      |> chase(event, :form_reminded_at, days >= @reminder_after_days, now, :reminded, fn ->
        SinghSabha.Events.EventNotifier.anand_karaj_form_reminder(event)
        log(event.id, "reminded")
      end)
      |> chase(event, :form_overdue_at, reminded_long_ago?(event, now), now, :overdue, fn ->
        SinghSabha.Events.EventNotifier.anand_karaj_form_overdue(event, days)
        log(event.id, "overdue")
      end)
    end)
  end

  defp reminded_long_ago?(%{form_reminded_at: %DateTime{} = at}, now),
    do: DateTime.diff(now, at, :day) >= @overdue_after_reminder_days

  defp reminded_long_ago?(_event, _now), do: false

  defp waiting_since(event) do
    case form(event) do
      %Form{changes_note: note, updated_at: at} when is_binary(note) -> to_utc(at)
      _ -> event.approved_at
    end
  end

  defp to_utc(%NaiveDateTime{} = at), do: DateTime.from_naive!(at, "Etc/UTC")
  defp to_utc(at), do: at

  defp chase(acc, event, field, due?, now, key, send) do
    if due? and is_nil(Map.get(event, field)) do
      send.()
      Repo.update_all(from(e in Event, where: e.id == ^event.id), set: [{field, now}])
      Phoenix.PubSub.broadcast(SinghSabha.PubSub, "events", {:event_updated, event})
      Map.update!(acc, key, &(&1 + 1))
    else
      acc
    end
  end

  @doc "Every stored file for a form, for staff viewing and clean-up."
  def file_keys(%Form{} = form),
    do: Enum.reject(form.form_keys ++ [form.bride_id_key, form.groom_id_key], &is_nil/1)

  @doc "Deletes a booking's form files from storage (its row goes with the event)."
  def delete_files(%Event{} = event) do
    case Repo.get_by(Form, event_id: event.id) do
      nil -> :ok
      form -> delete_keys(file_keys(form))
    end
  end

  defp put_all(files) do
    Enum.reduce_while(files, :ok, fn {key, body, type}, :ok ->
      case Storage.put(key, body, type) do
        :ok ->
          {:cont, :ok}

        error ->
          delete_keys(for {k, _, _} <- files, k != key, do: k)
          {:halt, error}
      end
    end)
  end

  defp delete_keys(keys), do: Enum.each(keys, &Storage.delete/1)
end
