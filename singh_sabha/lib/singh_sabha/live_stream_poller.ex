defmodule SinghSabha.LiveStreamPoller do
  @moduledoc """
  Keeps the channel's live, upcoming and recent videos in ETS and broadcasts
  `{:live_stream_updated, status}` on the `"live_stream"` topic when it changes.

  Each refresh costs about 1 YouTube quota unit, so polling every two minutes
  stays well under the 10,000 unit daily quota.
  """
  use GenServer
  require Logger

  alias SinghSabha.YouTube

  @interval :timer.minutes(2)
  @table :live_stream_cache
  @topic "live_stream"
  @empty %{live: nil, upcoming: nil, recent: []}

  def start_link(_), do: GenServer.start_link(__MODULE__, [], name: __MODULE__)

  def topic, do: @topic

  @doc "The latest status: `%{live: video | nil, upcoming: video | nil, recent: [video]}`."
  def get_status do
    case :ets.whereis(@table) != :undefined && :ets.lookup(@table, :status) do
      [{:status, status}] -> status
      _ -> @empty
    end
  end

  @doc "The video that is live right now, if any."
  def get_live_stream, do: get_status().live

  @doc false
  # Replaces the cached status and notifies subscribers. Used by refreshes and tests.
  def put_status(status) do
    status = Map.merge(@empty, status)
    :ets.insert(@table, {:status, status})
    Phoenix.PubSub.broadcast(SinghSabha.PubSub, @topic, {:live_stream_updated, status})
    status
  end

  @impl true
  def init(_) do
    :ets.new(@table, [:named_table, :public, read_concurrency: true])
    :ets.insert(@table, {:status, @empty})

    if Application.get_env(:singh_sabha, :poll_live_stream, true), do: send(self(), :refresh)

    {:ok, %{}}
  end

  @impl true
  def handle_info(:refresh, state) do
    case YouTube.fetch_status() do
      {:ok, status} ->
        if status != get_status(), do: put_status(status)

      {:error, reason} ->
        Logger.warning("YouTube fetch failed: #{inspect(reason)}")
    end

    Process.send_after(self(), :refresh, @interval)
    {:noreply, state}
  end
end
