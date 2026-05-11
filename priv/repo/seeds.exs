alias LeadFlow.Accounts
alias LeadFlow.Pipelines

{:ok, org} =
  case Accounts.create_organization(%{name: "Acme Sales", slug: "acme-sales"}) do
    {:ok, org} -> {:ok, org}
    {:error, _} -> {:ok, Enum.find(Accounts.list_organizations(), &(&1.slug == "acme-sales"))}
  end

{:ok, _pipeline} = Pipelines.ensure_default_pipeline(org.id)

if Accounts.list_users(org.id) == [] do
  {:ok, owner} =
    Accounts.create_user(org.id, %{
      "name" => "Asha Owner",
      "email" => "owner@leadflow.local",
      "password" => "leadflow123",
      "role" => "owner",
      "active" => true,
      "available" => false
    })

  {:ok, caller} =
    Accounts.create_user(
      org.id,
      %{
        "name" => "Ravi Caller",
        "email" => "caller@leadflow.local",
        "password" => "leadflow123",
        "role" => "telecaller",
        "active" => true,
        "available" => true
      },
      owner
    )

  {:ok, team} =
    Accounts.create_team(
      org.id,
      %{"name" => "Inbound Closers", "description" => "Default sales calling team"},
      owner
    )

  {:ok, _team} = Accounts.replace_team_members(team, [caller.id], owner)
end
