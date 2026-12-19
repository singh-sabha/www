defmodule SinghSabha.Workers.Poster do
  use Oban.Worker, queue: :posters, max_attempts: 1

  require Logger

  alias ReqLLM.Message.ContentPart

  alias SinghSabhaWeb.Helpers.Timezone

  alias SinghSabha.Events
  alias SinghSabha.Drafts

  @model "google:gemini-3.1-flash-lite"

  @impl Oban.Worker
  def perform(%Oban.Job{args: %{"id" => id} = args}) do
    process(args)
  rescue
    exception ->
      fail(
        id,
        "The assistant is unavailable right now. Please try again later.",
        {:error, exception}
      )
  end

  defp process(%{"id" => id, "key" => key, "filename" => filename}) do
    with {:ok, response} <- extract_events(key, filename),
         {:ok, %{draft: draft}} <- build_events(response, key) do
      Logger.info("created draft #{draft.id}")

      Phoenix.PubSub.broadcast(SinghSabha.PubSub, "drafts", {:draft_created, draft.id})

      :ok
    else
      {:error, %ReqLLM.Error.API.Request{status: 503}} = error ->
        fail(id, "The assistant is busy right now. Please try again in a moment.", error)

      {:error, :events, changeset, _changes_so_far} ->
        fail(id, "Could not read valid events from this poster.", {:error, changeset})

      {:error, :draft, changeset, _changes_so_far} ->
        fail(id, "Could not create a draft from this poster.", {:error, changeset})

      {:error, _reason} = error ->
        fail(id, "Could not extract event details from this image.", error)
    end
  end

  # Logs the failure and tells the UI, so the upload doesn't spin forever.
  defp fail(id, message, {:error, reason} = error) do
    Logger.error("poster #{id} failed: #{inspect(reason)}")
    Phoenix.PubSub.broadcast(SinghSabha.PubSub, "drafts", {:poster_failed, id, message})
    error
  end

  defp extract_events(key, filename) do
    Logger.info("extracting events for #{filename}...")

    event_types =
      Events.list_event_types(:all)
      |> Enum.map(& &1.display_name)

    prompt = """
    Extract every distinct event listed on this poster. Posters often list a
    full week's or month's program with multiple separate entries — extract
    ALL of them as separate events, even if several events fall on the same
    date. Do not merge multiple entries into one.
    The poster may contain Punjabi (Gurmukhi script), English, or a mix of both.
    - Translate any Punjabi text into natural English - do not transliterate.
      Proper nouns and terms commonly used as-is in English (e.g. "Gurdwara",
      "Vaisakhi", "Kirtan") can stay in their common English spelling rather
      than being awkwardly translated.
    - All output fields must be in English.
    - If a field isn't present for a given event, omit it.
    - For "type", choose the single best match for each event from this list:
    #{event_types}
    - If the poster states a year only once (e.g. in a title or header), apply
      that year to every event's date.
    - Format "start" and "end" exactly as: YYYY-MM-DDTHH:MM (24-hour time).
      For example, October 5 2026 at 9:00 AM is "2026-10-05T09:00". If no
      time is given for an event, use "00:00".
    """

    image_binary =
      "singh-sabha-posters"
      |> ExAws.S3.get_object(key)
      |> ExAws.request!()
      |> Map.fetch!(:body)

    mime_type = MIME.from_path(filename)

    messages = [
      ReqLLM.Context.user([
        ContentPart.text(prompt),
        ContentPart.image(image_binary, mime_type)
      ])
    ]

    schema = %{
      "type" => "object",
      "properties" => %{
        "events" => %{
          "type" => "array",
          "items" => %{
            "type" => "object",
            "properties" => %{
              "occasion" => %{
                "type" => "string"
              },
              "start" => %{
                "type" => "string",
                "description" => "Format: YYYY-MM-DDTHH:MM"
              },
              "end" => %{
                "type" => "string",
                "description" => "Format: YYYY-MM-DDTHH:MM"
              },
              "type" => %{
                "type" => "string",
                "enum" => event_types
              },
              "note" => %{
                "type" => "string"
              }
            },
            "required" => ["occasion", "start", "end", "type"]
          }
        }
      },
      "required" => ["events"]
    }

    case ReqLLM.generate_object(@model, messages, schema) do
      {:ok, response} ->
        Logger.info("successfully extracted events for #{filename}!")
        {:ok, ReqLLM.Response.object(response)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp build_events(%{"events" => events}, key) do
    Logger.info("building draft with events...")

    name_to_id =
      Events.list_event_types(:all)
      |> Map.new(&{&1.display_name, &1.id})

    events
    |> Enum.reduce_while({:ok, []}, fn event, {:ok, acc} ->
      with {:ok, type_id} <- fetch_type_id(name_to_id, event["type"]),
           params <-
             event
             |> normalize_times()
             |> Map.merge(%{"is_deposit_paid" => true, "is_verified" => true, "type" => type_id})
             |> Timezone.convert_datetime_params() do
        {:cont, {:ok, [params | acc]}}
      else
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
    |> case do
      {:ok, event_params} ->
        Drafts.create_draft(%{
          "image_path" => key,
          "status" => "pending",
          "events" => Enum.reverse(event_params)
        })

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Posters often give only a start time, or only a date. The model reports a
  # missing time as 00:00 and may repeat the start as the end. Date-only events
  # become all-day; a missing or non-positive end becomes start + 1 hour, so the
  # event passes validation and the admin can adjust it during review.
  @doc false
  def normalize_times(%{"start" => start} = event) when is_binary(start) do
    finish = event["end"]

    with {:ok, start_at} <- parse_local(start) do
      end_at =
        case parse_local(finish) do
          {:ok, end_at} -> end_at
          _ -> nil
        end

      cond do
        date_only?(start_at) and (is_nil(end_at) or date_only?(end_at)) ->
          Map.merge(event, %{"all_day" => true, "end" => format_local(end_at || start_at)})

        is_nil(end_at) or NaiveDateTime.compare(end_at, start_at) != :gt ->
          Map.put(event, "end", format_local(NaiveDateTime.add(start_at, 3600)))

        true ->
          event
      end
    else
      _ -> event
    end
  end

  def normalize_times(event), do: event

  defp parse_local(value) when is_binary(value) and byte_size(value) == 16,
    do: NaiveDateTime.from_iso8601(value <> ":00")

  defp parse_local(_value), do: :error

  defp date_only?(%NaiveDateTime{hour: 0, minute: 0}), do: true
  defp date_only?(_datetime), do: false

  defp format_local(datetime), do: Calendar.strftime(datetime, "%Y-%m-%dT%H:%M")

  defp fetch_type_id(name_to_id, type) do
    case Map.fetch(name_to_id, type) do
      {:ok, id} -> {:ok, id}
      :error -> {:error, {:unknown_event_type, type}}
    end
  end
end
