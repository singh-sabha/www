defmodule SinghSabha.Events.EventNotifierTest do
  use SinghSabha.DataCase, async: true

  import Swoosh.TestAssertions
  import SinghSabha.AccountsFixtures
  import SinghSabha.EventsFixtures

  alias SinghSabha.{Accounts, MailingLists, Repo}
  alias SinghSabha.Accounts.User
  alias SinghSabha.Events.EventNotifier

  defp with_role(user, role), do: user |> User.role_changeset(%{role: role}) |> Repo.update!()

  describe "admin_notification/1" do
    test "emails confirmed admins, mods and mailing list subscribers once each" do
      admin = user_fixture() |> with_role("admin")
      mod = user_fixture() |> with_role("mod")
      _regular = user_fixture()
      _unconfirmed_admin = unconfirmed_user_fixture() |> with_role("admin")
      {:ok, _} = MailingLists.subscribe(%{email: admin.email})
      {:ok, _} = MailingLists.subscribe(%{email: "office@example.com"})

      event = %{Repo.preload(event_fixture(), :event_type) | requested: ~D[2027-01-01]}
      assert {:ok, _} = EventNotifier.admin_notification(event)

      assert_email_sent(fn email ->
        recipients = email.to |> Enum.map(&elem(&1, 1)) |> Enum.sort()
        assert recipients == Enum.sort([admin.email, mod.email, "office@example.com"])
        assert email.subject =~ event.occasion
      end)
    end

    test "sends nothing when there is no staff or subscriber" do
      event = %{Repo.preload(event_fixture(), :event_type) | requested: ~D[2027-01-01]}
      assert {:ok, :no_subscribers} = EventNotifier.admin_notification(event)
      assert_no_email_sent()
    end
  end

  test "list_staff_emails/0 excludes regular and unconfirmed users" do
    admin = user_fixture() |> with_role("admin")
    _regular = user_fixture()
    _unconfirmed = unconfirmed_user_fixture() |> with_role("mod")

    assert Accounts.list_staff_emails() == [admin.email]
  end
end
