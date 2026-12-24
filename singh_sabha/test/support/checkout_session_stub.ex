defmodule SinghSabha.CheckoutSessionStub do
  @moduledoc "Test stand-in for Stripe.Checkout.Session.retrieve/1."

  def put(session_id, session), do: Process.put({__MODULE__, session_id}, session)

  def retrieve(session_id) do
    case Process.get({__MODULE__, session_id}) do
      nil ->
        {:error,
         %Stripe.Error{source: :stripe, code: :invalid_request_error, message: "No such session"}}

      session ->
        {:ok, session}
    end
  end
end
