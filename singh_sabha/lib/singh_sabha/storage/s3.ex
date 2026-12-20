defmodule SinghSabha.Storage.S3 do
  @moduledoc false
  @behaviour SinghSabha.Storage
  require Logger

  @impl true
  def put(key, body, content_type) do
    request = ExAws.S3.put_object(bucket(), key, body, content_type: content_type)

    case ExAws.request(request) do
      {:ok, _} ->
        :ok

      {:error, {:http_error, status, _}} when status in [403, 404] ->
        # SeaweedFS answers a write to a missing bucket with 403 or 404. Create
        # the bucket (harmless if it exists) and retry once.
        _ = ExAws.request(ExAws.S3.put_bucket(bucket(), "us-east-1"))

        case ExAws.request(request) do
          {:ok, _} -> :ok
          {:error, reason} -> {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  def get(key) do
    case ExAws.request(ExAws.S3.get_object(bucket(), key)) do
      {:ok, %{body: body, headers: headers}} ->
        {:ok, body, content_type(headers)}

      {:error, {:http_error, 404, _}} ->
        {:error, :not_found}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  def delete(key) do
    case ExAws.request(ExAws.S3.delete_object(bucket(), key)) do
      {:ok, _} ->
        :ok

      {:error, reason} ->
        Logger.warning("Could not delete #{key} from storage: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp bucket, do: SinghSabha.Storage.bucket()

  defp content_type(headers) do
    Enum.find_value(headers, "application/octet-stream", fn {name, value} ->
      String.downcase(name) == "content-type" && value
    end)
  end
end
