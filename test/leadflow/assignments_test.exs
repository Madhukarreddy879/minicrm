defmodule LeadFlow.AssignmentsTest do
  use LeadFlow.DataCase

  alias LeadFlow.Accounts
  alias LeadFlow.Assignments
  alias LeadFlow.Assignments.LeadAssignment
  alias LeadFlow.Leads
  alias LeadFlow.Pipelines

  test "automatically assigns new leads in round-robin order" do
    org = organization_fixture()
    {:ok, caller_a} = telecaller_fixture(org, "Asha")
    {:ok, caller_b} = telecaller_fixture(org, "Bina")
    {:ok, team} = team_fixture(org, [caller_a, caller_b])

    {:ok, _rule} =
      Assignments.create_rule(org.id, %{
        "name" => "Default round robin",
        "team_id" => team.id,
        "priority" => 1
      })

    {:ok, lead_1} = Leads.create_lead(org.id, %{"name" => "Lead 1", "phone" => "9100000001"})
    {:ok, lead_2} = Leads.create_lead(org.id, %{"name" => "Lead 2", "phone" => "9100000002"})
    {:ok, lead_3} = Leads.create_lead(org.id, %{"name" => "Lead 3", "phone" => "9100000003"})

    assert lead_1.assigned_user_id == caller_a.id
    assert lead_2.assigned_user_id == caller_b.id
    assert lead_3.assigned_user_id == caller_a.id

    events = Assignments.list_events(org.id)
    assert Enum.count(events, &(&1.event_type == "assigned")) == 3
  end

  test "skips inactive unavailable and non-telecaller team members" do
    org = organization_fixture()
    {:ok, inactive} = telecaller_fixture(org, "Inactive", %{"active" => false})
    {:ok, unavailable} = telecaller_fixture(org, "Unavailable", %{"available" => false})
    {:ok, manager} = manager_fixture(org, "Manager")
    {:ok, caller} = telecaller_fixture(org, "Caller")
    {:ok, team} = team_fixture(org, [inactive, unavailable, manager, caller])

    {:ok, _rule} =
      Assignments.create_rule(org.id, %{
        "name" => "Available callers only",
        "team_id" => team.id,
        "priority" => 1
      })

    assert {:ok, lead} =
             Leads.create_lead(org.id, %{"name" => "Eligible Lead", "phone" => "9100000004"})

    assert lead.assigned_user_id == caller.id
  end

  test "max active lead limit removes callers over cap" do
    org = organization_fixture()
    {:ok, caller_a} = telecaller_fixture(org, "Asha")
    {:ok, caller_b} = telecaller_fixture(org, "Bina")
    {:ok, team} = team_fixture(org, [caller_a, caller_b])

    {:ok, _rule} =
      Assignments.create_rule(org.id, %{
        "name" => "Capped round robin",
        "team_id" => team.id,
        "priority" => 1,
        "max_active_leads_per_user" => 1
      })

    {:ok, lead_1} = Leads.create_lead(org.id, %{"name" => "Lead 1", "phone" => "9100000005"})
    {:ok, lead_2} = Leads.create_lead(org.id, %{"name" => "Lead 2", "phone" => "9100000006"})
    {:ok, lead_3} = Leads.create_lead(org.id, %{"name" => "Lead 3", "phone" => "9100000007"})

    assert lead_1.assigned_user_id == caller_a.id
    assert lead_2.assigned_user_id == caller_b.id
    refute lead_3.assigned_user_id
  end

  test "rule filters match source campaign city pipeline and priority" do
    org = organization_fixture()
    {:ok, caller} = telecaller_fixture(org, "Caller")
    {:ok, team} = team_fixture(org, [caller])
    {:ok, source} = Leads.create_source(org.id, %{"name" => "Website"})

    {:ok, campaign} =
      Leads.create_campaign(org.id, %{"name" => "May", "lead_source_id" => source.id})

    pipeline = Pipelines.get_default_pipeline!(org.id)

    {:ok, _rule} =
      Assignments.create_rule(org.id, %{
        "name" => "Website Pune urgent",
        "team_id" => team.id,
        "priority" => 1,
        "filter_pipeline_id" => pipeline.id,
        "filter_lead_source_id" => source.id,
        "filter_campaign_id" => campaign.id,
        "filter_city" => "Pune",
        "filter_priority" => "urgent"
      })

    {:ok, matching} =
      Leads.create_lead(org.id, %{
        "name" => "Matching",
        "phone" => "9100000008",
        "lead_source_id" => source.id,
        "campaign_id" => campaign.id,
        "city" => "pune",
        "priority" => "urgent"
      })

    {:ok, nonmatching} =
      Leads.create_lead(org.id, %{
        "name" => "Nonmatching",
        "phone" => "9100000009",
        "lead_source_id" => source.id,
        "campaign_id" => campaign.id,
        "city" => "Mumbai",
        "priority" => "urgent"
      })

    assert matching.assigned_user_id == caller.id
    refute nonmatching.assigned_user_id
  end

  test "concurrent lead creation keeps one active assignment per lead" do
    org = organization_fixture()
    Pipelines.ensure_default_pipeline(org.id)
    {:ok, caller_a} = telecaller_fixture(org, "Asha")
    {:ok, caller_b} = telecaller_fixture(org, "Bina")
    {:ok, team} = team_fixture(org, [caller_a, caller_b])

    {:ok, _rule} =
      Assignments.create_rule(org.id, %{
        "name" => "Concurrent rule",
        "team_id" => team.id,
        "priority" => 1
      })

    1..4
    |> Task.async_stream(
      fn index ->
        Leads.create_lead(org.id, %{
          "name" => "Concurrent #{index}",
          "phone" => "920000000#{index}"
        })
      end,
      max_concurrency: 4,
      timeout: :infinity
    )
    |> Enum.each(fn result -> assert {:ok, {:ok, _lead}} = result end)

    assignments =
      Repo.all(
        from a in LeadAssignment,
          where: a.organization_id == ^org.id and a.status == "active"
      )

    assert length(assignments) == 4
    assert Enum.all?(assignments, &(&1.assigned_user_id in [caller_a.id, caller_b.id]))
  end

  test "rule associations must belong to the same organization" do
    org = organization_fixture()
    other = organization_fixture()
    {:ok, _caller} = telecaller_fixture(org, "Caller")
    {:ok, other_caller} = telecaller_fixture(other, "Other")
    {:ok, other_team} = team_fixture(other, [other_caller])

    assert {:error, changeset} =
             Assignments.create_rule(org.id, %{
               "name" => "Cross tenant",
               "team_id" => other_team.id,
               "priority" => 1
             })

    assert %{team_id: ["does not belong to this organization"]} = errors_on(changeset)
  end

  defp telecaller_fixture(org, name, attrs \\ %{}) do
    Accounts.create_user(
      org.id,
      Map.merge(
        %{
          "name" => name,
          "email" => unique_email(),
          "password" => "password123",
          "role" => "telecaller",
          "active" => true,
          "available" => true
        },
        attrs
      )
    )
  end

  defp manager_fixture(org, name) do
    Accounts.create_user(org.id, %{
      "name" => name,
      "email" => unique_email(),
      "password" => "password123",
      "role" => "manager",
      "active" => true,
      "available" => true
    })
  end

  defp team_fixture(org, users) do
    {:ok, team} = Accounts.create_team(org.id, %{"name" => "Calling #{System.unique_integer()}"})
    {:ok, team} = Accounts.replace_team_members(team, Enum.map(users, & &1.id))
    {:ok, team}
  end
end
