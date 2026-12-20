defmodule SinghSabha.Storage do
  @moduledoc """
  Object storage for gallery photos and uploaded posters, in one bucket. Production and dev use SeaweedFS through
  its S3 API (`SinghSabha.Storage.S3`); tests use `SinghSabha.Storage.Memory`.
  """

  @callback put(key :: String.t(), body :: binary(), content_type :: String.t()) ::
              :ok | {:error, term()}
  @callback get(key :: String.t()) :: {:ok, binary(), String.t()} | {:error, :not_found | term()}
  @callback delete(key :: String.t()) :: :ok | {:error, term()}

  @doc "The one SeaweedFS bucket the app uses; keys are prefixed `posters/` or `gallery/`."
  def bucket, do: "singh-sabha-media"

  def put(key, body, content_type), do: impl().put(key, body, content_type)
  def get(key), do: impl().get(key)
  def delete(key), do: impl().delete(key)

  defp impl, do: Application.get_env(:singh_sabha, :storage, SinghSabha.Storage.S3)
end
