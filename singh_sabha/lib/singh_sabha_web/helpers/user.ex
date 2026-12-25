defmodule SinghSabhaWeb.Helpers.User do
  alias SinghSabhaWeb.Components.AnimalAvatar

  @doc "Guest display name; the animal matches the avatar shown for the same name."
  def generate_guest_name(seed), do: "Anonymous #{AnimalAvatar.animal_for(seed)}"

  def privileged?(%SinghSabha.Accounts.Scope{user: user}), do: user.role in ~w(mod admin)
  def privileged?(%{current_scope: scope}), do: privileged?(scope)
  def privileged?(_), do: false

  def admin?(%SinghSabha.Accounts.Scope{user: user}), do: user.role == "admin"
  def admin?(_), do: false
end
