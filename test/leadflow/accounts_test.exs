defmodule LeadFlow.AccountsTest do
  use LeadFlow.DataCase, async: true

  alias LeadFlow.Accounts

  test "authenticates active users and rejects bad passwords" do
    user = user_fixture(%{"password" => "password123"})

    assert {:ok, authed} = Accounts.authenticate_user(user.email, "password123")
    assert authed.id == user.id
    assert :error = Accounts.authenticate_user(user.email, "wrong-password")
  end

  test "scopes users by organization" do
    org_a = organization_fixture()
    org_b = organization_fixture()

    {:ok, user_a} =
      Accounts.create_user(org_a.id, %{
        "name" => "A",
        "email" => unique_email(),
        "password" => "password123",
        "role" => "telecaller"
      })

    {:ok, user_b} =
      Accounts.create_user(org_b.id, %{
        "name" => "B",
        "email" => unique_email(),
        "password" => "password123",
        "role" => "telecaller"
      })

    assert [%{id: user_a_id}] = Accounts.list_users(org_a.id)
    assert [%{id: user_b_id}] = Accounts.list_users(org_b.id)
    assert user_a_id == user_a.id
    assert user_b_id == user_b.id
  end

  test "api tokens resolve user and organization" do
    user = user_fixture(%{"role" => "telecaller", "available" => true})
    token = Accounts.generate_api_token(user)

    assert resolved = Accounts.get_user_by_api_token(token)
    assert resolved.id == user.id
    assert resolved.organization.id == user.organization_id
  end

  test "teams are tenant scoped and can replace members" do
    org = organization_fixture()

    {:ok, caller} =
      Accounts.create_user(org.id, %{
        "name" => "Caller",
        "email" => unique_email(),
        "password" => "password123",
        "role" => "telecaller"
      })

    {:ok, team} = Accounts.create_team(org.id, %{"name" => "North"})

    assert {:ok, team} = Accounts.replace_team_members(team, [caller.id])
    assert [%{user_id: user_id}] = team.team_members
    assert user_id == caller.id
  end
end
