defmodule SinghSabha.Schema do
  @moduledoc """
  `use SinghSabha.Schema` in place of `use Ecto.Schema`: primary and foreign
  keys are UUIDv7.
  """
  defmacro __using__(_opts) do
    quote do
      use Ecto.Schema
      @primary_key {:id, SinghSabha.UUIDv7, autogenerate: true}
      @foreign_key_type SinghSabha.UUIDv7
    end
  end
end
