defmodule SinghSabha.Storage.Memory do
  @moduledoc false
  @behaviour SinghSabha.Storage

  @table :singh_sabha_memory_storage

  @impl true
  def put(key, body, content_type) do
    :ets.insert(table(), {key, body, content_type})
    :ok
  end

  @impl true
  def get(key) do
    case :ets.lookup(table(), key) do
      [{^key, body, content_type}] -> {:ok, body, content_type}
      [] -> {:error, :not_found}
    end
  end

  @impl true
  def delete(key) do
    :ets.delete(table(), key)
    :ok
  end

  @doc "Creates the backing table, owned by a long-lived process. Call once from test_helper.exs."
  def start do
    parent = self()

    spawn(fn ->
      :ets.new(@table, [:named_table, :public, :set])
      send(parent, :memory_storage_ready)
      Process.sleep(:infinity)
    end)

    receive do
      :memory_storage_ready -> :ok
    end
  end

  defp table, do: @table
end
