defmodule LeadFlow.LeadsTest do
  use LeadFlow.DataCase, async: true

  alias LeadFlow.Leads
  alias LeadFlow.Accounts
  alias LeadFlow.Pipelines

  test "default pipeline is created with ordered stages" do
    org = organization_fixture()

    assert {:ok, pipeline} = Pipelines.ensure_default_pipeline(org.id)

    assert Enum.map(pipeline.stages, & &1.category) == [
             "new",
             "active",
             "follow_up",
             "won",
             "lost"
           ]

    assert {:ok, same_pipeline} = Pipelines.ensure_default_pipeline(org.id)
    assert same_pipeline.id == pipeline.id
  end

  test "creates leads in tenant default pipeline and records stage history" do
    actor = user_fixture()

    assert {:ok, lead} =
             Leads.create_lead(
               actor.organization_id,
               %{"name" => "Priya Lead", "phone" => "9990011223"},
               actor
             )

    assert lead.pipeline.organization_id == actor.organization_id
    assert lead.pipeline_stage.category == "new"
    assert [%{to_stage_id: stage_id}] = lead.stage_changes
    assert stage_id == lead.pipeline_stage_id
  end

  test "moves lead between stages and records history" do
    actor = user_fixture()

    {:ok, lead} =
      Leads.create_lead(
        actor.organization_id,
        %{"name" => "Stage Lead", "phone" => "9990011224"},
        actor
      )

    pipeline = Pipelines.get_default_pipeline!(actor.organization_id)
    active_stage = Enum.find(pipeline.stages, &(&1.category == "active"))

    assert {:ok, moved} = Leads.move_lead_to_stage(lead, active_stage.id, actor)
    assert moved.pipeline_stage_id == active_stage.id
    assert Enum.count(moved.stage_changes) == 2
  end

  test "reorders stages without violating position uniqueness" do
    org = organization_fixture()
    {:ok, pipeline} = Pipelines.ensure_default_pipeline(org.id)

    ordered_ids =
      pipeline.stages
      |> Enum.reverse()
      |> Enum.map(& &1.id)

    assert {:ok, _changes} = Pipelines.reorder_stages(org.id, pipeline.id, ordered_ids)

    reordered = Pipelines.get_pipeline!(org.id, pipeline.id)
    assert Enum.map(reordered.stages, & &1.id) == ordered_ids
  end

  test "detects duplicate phone/email inside organization only" do
    actor = user_fixture()
    other = user_fixture()

    {:ok, _lead} =
      Leads.create_lead(
        actor.organization_id,
        %{"name" => "Duplicate", "phone" => "9990011225", "email" => "dup@example.com"},
        actor
      )

    assert Leads.duplicate_exists?(actor.organization_id, %{"phone" => "9990011225"})
    refute Leads.duplicate_exists?(other.organization_id, %{"phone" => "9990011225"})
  end

  test "custom field definitions and values are tenant scoped" do
    actor = user_fixture()

    {:ok, lead} =
      Leads.create_lead(actor.organization_id, %{"name" => "Custom Field Lead"}, actor)

    {:ok, field} =
      Leads.create_custom_field_definition(actor.organization_id, %{
        "name" => "Budget Size",
        "key" => "Budget Size",
        "field_type" => "text"
      })

    assert {:ok, value} = Leads.upsert_custom_field_value(lead, field, "10L")
    assert value.value == "10L"
  end

  test "custom field values validate required and typed definitions" do
    actor = user_fixture()
    {:ok, lead} = Leads.create_lead(actor.organization_id, %{"name" => "Typed Lead"}, actor)

    {:ok, required_field} =
      Leads.create_custom_field_definition(actor.organization_id, %{
        "name" => "Budget",
        "key" => "budget",
        "field_type" => "number",
        "required" => true
      })

    assert {:error, changeset} = Leads.upsert_custom_field_value(lead, required_field, "")
    assert %{value: ["can't be blank"]} = errors_on(changeset)

    assert {:error, changeset} = Leads.upsert_custom_field_value(lead, required_field, "10L")
    assert %{value: ["must be a number"]} = errors_on(changeset)
  end

  test "lead associations must belong to the same organization" do
    actor = user_fixture()
    other = user_fixture()

    {:ok, other_source} = Leads.create_source(other.organization_id, %{"name" => "Other"})

    assert {:error, changeset} =
             Leads.create_lead(actor.organization_id, %{
               "name" => "Cross tenant",
               "lead_source_id" => other_source.id,
               "assigned_user_id" => other.id
             })

    assert %{
             lead_source_id: ["does not belong to this organization"],
             assigned_user_id: ["does not belong to this organization"]
           } = errors_on(changeset)
  end

  test "imports preview CSV rows, detects duplicates and invalid rows, then commits valid rows" do
    actor = user_fixture()

    {:ok, _existing} =
      Leads.create_lead(actor.organization_id, %{
        "name" => "Existing",
        "phone" => "9000000001"
      })

    csv = """
    name,phone,email,city
    Fresh Lead,9000000002,fresh@example.com,Pune
    Existing Again,9000000001,duplicate@example.com,Mumbai
    Missing Contact,,,
    """

    mapping = %{
      "name" => "name",
      "phone" => "phone",
      "email" => "email",
      "city" => "city"
    }

    assert {:ok, import} =
             Leads.preview_lead_import(actor.organization_id, actor, "leads.csv", csv, mapping)

    assert import.total_rows == 3
    assert import.valid_rows == 1
    assert import.duplicate_rows == 1
    assert import.invalid_rows == 1

    assert {:ok, imported} = Leads.import_previewed_leads(import, actor)
    assert imported.imported_rows == 1
    assert Leads.duplicate_exists?(actor.organization_id, %{"phone" => "9000000002"})
  end

  test "manual assignment validates tenant and team membership" do
    org = organization_fixture()

    {:ok, caller} =
      Accounts.create_user(org.id, %{
        "name" => "Caller",
        "email" => unique_email(),
        "password" => "password123",
        "role" => "telecaller"
      })

    {:ok, outsider} =
      Accounts.create_user(org.id, %{
        "name" => "Outsider",
        "email" => unique_email(),
        "password" => "password123",
        "role" => "telecaller"
      })

    {:ok, team} = Accounts.create_team(org.id, %{"name" => "Calling"})
    {:ok, _team} = Accounts.replace_team_members(team, [caller.id])
    {:ok, lead} = Leads.create_lead(org.id, %{"name" => "Assign Me", "phone" => "9000000003"})

    assert {:ok, assigned} =
             Leads.assign_lead(lead, %{
               "assigned_team_id" => team.id,
               "assigned_user_id" => caller.id
             })

    assert assigned.assigned_team_id == team.id
    assert assigned.assigned_user_id == caller.id

    assert {:error, changeset} =
             Leads.assign_lead(assigned, %{
               "assigned_team_id" => team.id,
               "assigned_user_id" => outsider.id
             })

    assert %{assigned_user_id: ["is not a member of this team"]} = errors_on(changeset)
  end

  test "lead filters include campaign team and date range" do
    org = organization_fixture()

    {:ok, caller} =
      Accounts.create_user(org.id, %{
        "name" => "Caller",
        "email" => unique_email(),
        "password" => "password123",
        "role" => "telecaller"
      })

    {:ok, team} = Accounts.create_team(org.id, %{"name" => "Filter Team"})
    {:ok, _team} = Accounts.replace_team_members(team, [caller.id])
    {:ok, source} = Leads.create_source(org.id, %{"name" => "Website"})

    {:ok, campaign} =
      Leads.create_campaign(org.id, %{"name" => "May", "lead_source_id" => source.id})

    {:ok, lead} =
      Leads.create_lead(org.id, %{
        "name" => "Filtered",
        "phone" => "9000000004",
        "campaign_id" => campaign.id,
        "assigned_team_id" => team.id,
        "assigned_user_id" => caller.id
      })

    today = Date.to_iso8601(Date.utc_today())

    assert [%{id: id}] =
             Leads.list_leads(org.id,
               campaign_id: campaign.id,
               team_id: team.id,
               from_date: today,
               to_date: today
             )

    assert id == lead.id
  end
end
