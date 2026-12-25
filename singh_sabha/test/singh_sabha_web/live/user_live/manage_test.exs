defmodule SinghSabhaWeb.UserLive.ManageTest do
  use SinghSabhaWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import SinghSabha.AccountsFixtures

  alias SinghSabha.{Accounts, Repo}
  alias SinghSabha.Accounts.{Scope, User}

  defp with_role(user, role), do: user |> User.role_changeset(%{role: role}) |> Repo.update!()

  setup %{conn: conn} do
    admin = user_fixture(%{full_name: "Asha Admin"}) |> with_role("admin")
    mod = user_fixture(%{full_name: "Manpreet Mod"}) |> with_role("mod")
    member = unconfirmed_user_fixture(%{full_name: "Uday User"})

    %{conn: conn, admin: admin, mod: mod, member: member}
  end

  describe "access" do
    test "admins see every user", %{conn: conn} = ctx do
      {:ok, view, _html} = live(log_in_user(conn, ctx.admin), ~p"/users/manage")

      for user <- [ctx.admin, ctx.mod, ctx.member],
          do: assert(has_element?(view, "#users-#{user.id}"))

      assert has_element?(view, "#role-badge-#{ctx.mod.id}", "mod")
      assert has_element?(view, "#unconfirmed-#{ctx.member.id}")
      assert has_element?(view, "#confirmed-#{ctx.mod.id}")
    end

    test "mods are redirected", %{conn: conn, mod: mod} do
      assert {:error, {:redirect, %{to: "/calendar", flash: %{"error" => _}}}} =
               live(log_in_user(conn, mod), ~p"/users/manage")
    end

    test "users are redirected", %{conn: conn, member: member} do
      assert {:error, {:redirect, %{to: "/calendar", flash: %{"error" => _}}}} =
               live(log_in_user(conn, member), ~p"/users/manage")
    end

    test "signed-out visitors are sent to log in", %{conn: conn} do
      assert {:error, {:redirect, %{to: "/users/log-in", flash: %{"error" => _}}}} =
               live(conn, ~p"/users/manage")
    end

    test "the navbar links to the page for admins only", %{conn: conn} = ctx do
      {:ok, view, _html} = live(log_in_user(conn, ctx.admin), ~p"/calendar")
      assert view |> find_live_child("navbar") |> has_element?("#navbar-users-link")

      {:ok, view, _html} = live(log_in_user(build_conn(), ctx.mod), ~p"/calendar")
      refute view |> find_live_child("navbar") |> has_element?("#navbar-users-link")
    end
  end

  describe "search and filter" do
    setup %{conn: conn, admin: admin}, do: %{conn: log_in_user(conn, admin)}

    test "search matches name or email", %{conn: conn} = ctx do
      {:ok, view, _html} = live(conn, ~p"/users/manage")

      view |> form("#user-search", %{"q" => "manpreet"}) |> render_change()
      assert_patch(view, ~p"/users/manage?q=manpreet")
      assert has_element?(view, "#users-#{ctx.mod.id}")
      refute has_element?(view, "#users-#{ctx.member.id}")

      view |> form("#user-search", %{"q" => ctx.member.email}) |> render_change()
      assert has_element?(view, "#users-#{ctx.member.id}")
      refute has_element?(view, "#users-#{ctx.mod.id}")

      view |> form("#user-search", %{"q" => "nobody-by-this-name"}) |> render_change()
      refute has_element?(view, "#users-#{ctx.member.id}")
      assert has_element?(view, "#users-empty")
    end

    test "role filter narrows the list", %{conn: conn} = ctx do
      {:ok, view, _html} = live(conn, ~p"/users/manage")

      view |> element("#role-filter-mod") |> render_click()
      assert_patch(view, ~p"/users/manage?role=mod")
      assert has_element?(view, "#users-#{ctx.mod.id}")
      refute has_element?(view, "#users-#{ctx.admin.id}")
      refute has_element?(view, "#users-#{ctx.member.id}")

      {:ok, view, _html} = live(conn, ~p"/users/manage?role=user&q=uday")
      assert has_element?(view, "#users-#{ctx.member.id}")
      refute has_element?(view, "#users-#{ctx.mod.id}")
    end

    test "show more loads the next page", %{conn: conn} do
      for _ <- 1..25, do: unconfirmed_user_fixture()

      {:ok, view, _html} = live(conn, ~p"/users/manage")
      assert length(rows(view)) == 25

      view |> element("#show-more") |> render_click()
      assert length(rows(view)) == 28
      refute has_element?(view, "#show-more")
    end
  end

  describe "changing roles" do
    setup %{conn: conn, admin: admin}, do: %{conn: log_in_user(conn, admin)}

    test "promotes and demotes with a confirmation", %{conn: conn, member: member} do
      {:ok, view, _html} = live(conn, ~p"/users/manage")

      assert has_element?(view, "#set-role-#{member.id}-mod[data-confirm]")
      view |> element("#set-role-#{member.id}-mod") |> render_click()
      assert has_element?(view, "#role-badge-#{member.id}", "mod")
      assert Repo.get!(User, member.id).role == "mod"

      view |> element("#set-role-#{member.id}-admin") |> render_click()
      assert has_element?(view, "#role-badge-#{member.id}", "admin")

      view |> element("#set-role-#{member.id}-user") |> render_click()
      assert has_element?(view, "#role-badge-#{member.id}", "user")
      assert Repo.get!(User, member.id).role == "user"
    end

    test "an admin has no role menu on their own row", %{conn: conn, admin: admin} do
      {:ok, view, _html} = live(conn, ~p"/users/manage")
      assert has_element?(view, "#users-#{admin.id}")
      refute has_element?(view, "#role-menu-#{admin.id}")

      # A forged event is refused by the context.
      render_click(view, "change_role", %{"id" => admin.id, "role" => "user"})
      assert Repo.get!(User, admin.id).role == "admin"
    end

    test "changes show up live on another admin's page", %{conn: conn} = ctx do
      other = user_fixture() |> with_role("admin")
      {:ok, view, _html} = live(conn, ~p"/users/manage")

      {:ok, _} = Accounts.change_user_role(Scope.for_user(other), ctx.mod, "user")
      assert has_element?(view, "#role-badge-#{ctx.mod.id}", "user")
    end

    test "an admin demoted elsewhere is sent away", %{conn: conn, admin: admin} do
      other = user_fixture() |> with_role("admin")
      {:ok, view, _html} = live(conn, ~p"/users/manage")

      {:ok, _} = Accounts.change_user_role(Scope.for_user(other), admin, "mod")
      assert_redirect(view, ~p"/calendar")
    end
  end

  defp rows(view) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("#users > li[id^='users-']:not(#users-empty)")
    |> Enum.to_list()
  end
end
