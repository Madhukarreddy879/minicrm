defmodule LeadFlow.AccountsFixtures do
  alias LeadFlow.Accounts

  def unique_email, do: "user#{System.unique_integer([:positive])}@example.com"

  def organization_fixture(attrs \\ %{}) do
    attrs =
      Enum.into(attrs, %{
        name: "Org #{System.unique_integer([:positive])}",
        slug: "org-#{System.unique_integer([:positive])}"
      })

    {:ok, org} = Accounts.create_organization(attrs)
    org
  end

  def user_fixture(attrs \\ %{}) do
    org = Map.get(attrs, :organization) || organization_fixture()

    params =
      attrs
      |> Map.drop([:organization])
      |> Enum.into(%{
        "name" => "Test User",
        "email" => unique_email(),
        "password" => "password123",
        "role" => "owner",
        "active" => true,
        "available" => false
      })

    {:ok, user} = Accounts.create_user(org.id, params)
    %{user | organization: org}
  end
end
