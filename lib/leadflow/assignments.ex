defmodule LeadFlow.Assignments do
  @moduledoc "Round-robin assignment rules, pointers, lead assignments, and audit events."

  import Ecto.Query

  alias Ecto.Multi

  alias LeadFlow.Accounts.{Team, TeamMember, User}

  alias LeadFlow.Assignments.{
    AssignmentEvent,
    AssignmentPointer,
    AssignmentRule,
    LeadAssignment
  }

  alias LeadFlow.Leads
  alias LeadFlow.Leads.{Campaign, Lead, LeadSource}
  alias LeadFlow.Pipelines.Pipeline
  alias LeadFlow.Repo

  def list_rules(organization_id) do
    AssignmentRule
    |> where([r], r.organization_id == ^organization_id)
    |> preload([
      :team,
      :filter_pipeline,
      :filter_lead_source,
      :filter_campaign,
      :assignment_pointer
    ])
    |> order_by([r], asc: r.priority, asc: r.name)
    |> Repo.all()
  end

  def get_rule!(organization_id, id) do
    AssignmentRule
    |> where([r], r.organization_id == ^organization_id and r.id == ^id)
    |> preload([
      :team,
      :filter_pipeline,
      :filter_lead_source,
      :filter_campaign,
      :assignment_pointer
    ])
    |> Repo.one!()
  end

  def create_rule(organization_id, attrs) do
    attrs =
      attrs
      |> stringify_attrs()
      |> normalize_rule_attrs()
      |> Map.put("organization_id", organization_id)

    changeset =
      %AssignmentRule{}
      |> AssignmentRule.changeset(attrs)
      |> validate_rule_associations(organization_id)

    Multi.new()
    |> Multi.insert(:rule, changeset)
    |> Multi.insert(:pointer, fn %{rule: rule} ->
      AssignmentPointer.changeset(%AssignmentPointer{}, %{
        organization_id: organization_id,
        assignment_rule_id: rule.id,
        team_id: rule.team_id,
        position: -1
      })
    end)
    |> Repo.transaction()
    |> case do
      {:ok, %{rule: rule}} -> {:ok, get_rule!(organization_id, rule.id)}
      {:error, _step, changeset, _changes} -> {:error, changeset}
    end
  end

  def update_rule(%AssignmentRule{} = rule, attrs) do
    attrs = attrs |> stringify_attrs() |> normalize_rule_attrs()

    changeset =
      rule
      |> AssignmentRule.changeset(attrs)
      |> validate_rule_associations(rule.organization_id)

    Multi.new()
    |> Multi.update(:rule, changeset)
    |> Multi.run(:pointer, fn repo, %{rule: rule} ->
      pointer = ensure_pointer(repo, rule)

      pointer
      |> AssignmentPointer.changeset(%{team_id: rule.team_id, position: -1})
      |> repo.update()
    end)
    |> Repo.transaction()
    |> case do
      {:ok, %{rule: rule}} -> {:ok, get_rule!(rule.organization_id, rule.id)}
      {:error, _step, changeset, _changes} -> {:error, changeset}
    end
  end

  def change_new_rule(attrs \\ %{}), do: AssignmentRule.changeset(%AssignmentRule{}, attrs)

  def change_rule(%AssignmentRule{} = rule, attrs \\ %{}),
    do: AssignmentRule.changeset(rule, attrs)

  def list_events(organization_id, opts \\ []) do
    AssignmentEvent
    |> where([e], e.organization_id == ^organization_id)
    |> maybe_filter_event_lead(Keyword.get(opts, :lead_id))
    |> preload([:lead, :assignment_rule, :assigned_team, :assigned_user])
    |> order_by([e], desc: e.inserted_at)
    |> limit(^Keyword.get(opts, :limit, 50))
    |> Repo.all()
  end

  def list_lead_assignments(organization_id, opts \\ []) do
    LeadAssignment
    |> where([a], a.organization_id == ^organization_id)
    |> maybe_filter_assignment_lead(Keyword.get(opts, :lead_id))
    |> preload([:lead, :assignment_rule, :assigned_team, :assigned_user])
    |> order_by([a], desc: a.assigned_at)
    |> limit(^Keyword.get(opts, :limit, 50))
    |> Repo.all()
  end

  def assign_lead(%Lead{} = lead, opts \\ []) do
    lead = Repo.preload(lead, [:pipeline, :pipeline_stage, :lead_source, :campaign])

    Repo.transaction(fn ->
      cond do
        lead.assigned_user_id ->
          event!(lead.organization_id, %{
            lead_id: lead.id,
            assigned_team_id: lead.assigned_team_id,
            assigned_user_id: lead.assigned_user_id,
            event_type: "skipped",
            reason: "Lead already has an assigned user."
          })

          {:error, :already_assigned}

        true ->
          lead.organization_id
          |> matching_rules(lead)
          |> Enum.reduce_while({:error, :no_eligible_rule}, fn rule, _acc ->
            case assign_with_rule(lead, rule, opts) do
              {:ok, assignment} -> {:halt, {:ok, assignment}}
              {:error, _reason} -> {:cont, {:error, :no_eligible_rule}}
            end
          end)
      end
    end)
    |> case do
      {:ok, {:ok, assignment}} ->
        {:ok, Repo.preload(assignment, [:lead, :assignment_rule, :assigned_team, :assigned_user])}

      {:ok, {:error, reason}} ->
        {:error, reason}

      {:error, reason} ->
        {:error, reason}
    end
  end

  def assign_lead(organization_id, lead_id, opts) do
    organization_id
    |> Leads.get_lead!(lead_id)
    |> assign_lead(opts)
  end

  def simulate_assignment(%Lead{} = lead) do
    lead = Repo.preload(lead, [:pipeline, :lead_source, :campaign])

    lead.organization_id
    |> matching_rules(lead)
    |> Enum.find_value(fn rule ->
      case eligible_users(rule) do
        [] -> nil
        users -> %{rule: rule, user: next_user(rule, users), eligible_count: length(users)}
      end
    end)
    |> case do
      nil ->
        {:error, :no_eligible_rule}

      simulation ->
        event!(lead.organization_id, %{
          lead_id: lead.id,
          assignment_rule_id: simulation.rule.id,
          assigned_team_id: simulation.rule.team_id,
          assigned_user_id: simulation.user.id,
          event_type: "simulated",
          reason: "Rule simulation selected #{simulation.user.name}.",
          metadata: %{"eligible_count" => simulation.eligible_count}
        })

        {:ok, simulation}
    end
  end

  defp assign_with_rule(%Lead{} = lead, %AssignmentRule{} = rule, opts) do
    users = eligible_users(rule)

    if users == [] do
      event!(lead.organization_id, %{
        lead_id: lead.id,
        assignment_rule_id: rule.id,
        assigned_team_id: rule.team_id,
        event_type: "skipped",
        reason: "No active available telecallers matched this rule."
      })

      {:error, :no_eligible_users}
    else
      pointer = lock_pointer(rule)
      user = next_user(%{rule | assignment_pointer: pointer}, users)
      now = DateTime.utc_now(:second)

      Multi.new()
      |> Multi.update_all(
        :release_previous_assignments,
        from(a in LeadAssignment,
          where:
            a.organization_id == ^lead.organization_id and a.lead_id == ^lead.id and
              a.status == "active"
        ),
        set: [status: "reassigned", released_at: now]
      )
      |> Multi.update(
        :lead,
        Lead.changeset(lead, %{
          assigned_team_id: rule.team_id,
          assigned_user_id: user.id,
          last_activity_at: now
        })
      )
      |> Multi.insert(
        :assignment,
        LeadAssignment.changeset(%LeadAssignment{}, %{
          organization_id: lead.organization_id,
          lead_id: lead.id,
          assignment_rule_id: rule.id,
          assigned_team_id: rule.team_id,
          assigned_user_id: user.id,
          status: "active",
          assigned_at: now
        })
      )
      |> Multi.update(
        :pointer,
        AssignmentPointer.changeset(pointer, %{
          last_assigned_user_id: user.id,
          position: selected_position(users, user)
        })
      )
      |> Multi.insert(:event, fn %{assignment: assignment} ->
        AssignmentEvent.changeset(%AssignmentEvent{}, %{
          organization_id: lead.organization_id,
          lead_id: lead.id,
          assignment_rule_id: rule.id,
          lead_assignment_id: assignment.id,
          assigned_team_id: rule.team_id,
          assigned_user_id: user.id,
          event_type: "assigned",
          reason: Keyword.get(opts, :reason, "Assigned by round-robin rule."),
          metadata: %{"eligible_count" => length(users)}
        })
      end)
      |> Repo.transaction()
      |> case do
        {:ok, %{assignment: assignment}} ->
          Phoenix.PubSub.broadcast(
            LeadFlow.PubSub,
            "organization:#{lead.organization_id}:assignments",
            {:lead_assigned, assignment}
          )

          {:ok, assignment}

        {:error, _step, changeset, _changes} ->
          {:error, changeset}
      end
    end
  end

  defp matching_rules(organization_id, %Lead{} = lead) do
    AssignmentRule
    |> where([r], r.organization_id == ^organization_id and r.active == true)
    |> maybe_match_filter(:filter_pipeline_id, lead.pipeline_id)
    |> maybe_match_filter(:filter_lead_source_id, lead.lead_source_id)
    |> maybe_match_filter(:filter_campaign_id, lead.campaign_id)
    |> maybe_match_filter(:filter_priority, lead.priority)
    |> maybe_match_city(lead.city)
    |> preload([:team, :assignment_pointer])
    |> order_by([r], asc: r.priority, asc: r.inserted_at)
    |> Repo.all()
  end

  defp maybe_match_filter(query, field, nil), do: where(query, [r], is_nil(field(r, ^field)))

  defp maybe_match_filter(query, field, value),
    do: where(query, [r], is_nil(field(r, ^field)) or field(r, ^field) == ^value)

  defp maybe_match_city(query, nil), do: where(query, [r], is_nil(r.filter_city))

  defp maybe_match_city(query, city) do
    city = downcase(city)
    where(query, [r], is_nil(r.filter_city) or fragment("lower(?)", r.filter_city) == ^city)
  end

  defp eligible_users(%AssignmentRule{} = rule) do
    base_query =
      from user in User,
        join: tm in TeamMember,
        on:
          tm.organization_id == user.organization_id and tm.user_id == user.id and
            tm.team_id == ^rule.team_id,
        join: team in Team,
        on: team.id == tm.team_id and team.organization_id == tm.organization_id,
        where:
          user.organization_id == ^rule.organization_id and user.role == "telecaller" and
            user.active == true and user.available == true and team.active == true,
        order_by: [asc: user.name, asc: user.id]

    base_query
    |> Repo.all()
    |> apply_max_active_limit(rule)
  end

  defp apply_max_active_limit(users, %AssignmentRule{max_active_leads_per_user: nil}), do: users

  defp apply_max_active_limit(users, %AssignmentRule{} = rule) do
    counts =
      Lead
      |> where(
        [l],
        l.organization_id == ^rule.organization_id and l.status == "open" and
          l.assigned_user_id in ^Enum.map(users, & &1.id)
      )
      |> group_by([l], l.assigned_user_id)
      |> select([l], {l.assigned_user_id, count(l.id)})
      |> Repo.all()
      |> Map.new()

    Enum.reject(users, fn user ->
      Map.get(counts, user.id, 0) >= rule.max_active_leads_per_user
    end)
  end

  defp lock_pointer(%AssignmentRule{} = rule) do
    ensure_pointer(Repo, rule)

    AssignmentPointer
    |> where(
      [p],
      p.organization_id == ^rule.organization_id and p.assignment_rule_id == ^rule.id and
        p.team_id == ^rule.team_id
    )
    |> lock("FOR UPDATE")
    |> Repo.one!()
  end

  defp ensure_pointer(repo, %AssignmentRule{} = rule) do
    attrs = %{
      organization_id: rule.organization_id,
      assignment_rule_id: rule.id,
      team_id: rule.team_id,
      position: -1
    }

    %AssignmentPointer{}
    |> AssignmentPointer.changeset(attrs)
    |> repo.insert(
      on_conflict: :nothing,
      conflict_target: [:organization_id, :assignment_rule_id, :team_id]
    )

    repo.one!(
      from p in AssignmentPointer,
        where:
          p.organization_id == ^rule.organization_id and p.assignment_rule_id == ^rule.id and
            p.team_id == ^rule.team_id
    )
  end

  defp next_user(%AssignmentRule{assignment_pointer: nil} = rule, users) do
    pointer = ensure_pointer(Repo, rule)
    next_user(%{rule | assignment_pointer: pointer}, users)
  end

  defp next_user(%AssignmentRule{assignment_pointer: pointer}, users) do
    Enum.at(users, rem(max(pointer.position, -1) + 1, length(users)))
  end

  defp selected_position(users, selected_user) do
    Enum.find_index(users, &(&1.id == selected_user.id)) || 0
  end

  defp event!(organization_id, attrs) do
    attrs =
      attrs
      |> Map.put(:organization_id, organization_id)
      |> stringify_attrs()

    %AssignmentEvent{}
    |> AssignmentEvent.changeset(attrs)
    |> Repo.insert!()
  end

  defp maybe_filter_event_lead(query, nil), do: query
  defp maybe_filter_event_lead(query, lead_id), do: where(query, [e], e.lead_id == ^lead_id)

  defp maybe_filter_assignment_lead(query, nil), do: query
  defp maybe_filter_assignment_lead(query, lead_id), do: where(query, [a], a.lead_id == ^lead_id)

  defp validate_rule_associations(changeset, organization_id) do
    changeset
    |> validate_tenant_id(:team_id, Team, organization_id)
    |> validate_tenant_id(:filter_pipeline_id, Pipeline, organization_id)
    |> validate_tenant_id(:filter_lead_source_id, LeadSource, organization_id)
    |> validate_tenant_id(:filter_campaign_id, Campaign, organization_id)
  end

  defp validate_tenant_id(changeset, field, schema, organization_id) do
    case Ecto.Changeset.get_field(changeset, field) do
      nil ->
        changeset

      id ->
        if Repo.exists?(
             from record in schema,
               where: record.organization_id == ^organization_id and record.id == ^id
           ) do
          changeset
        else
          Ecto.Changeset.add_error(changeset, field, "does not belong to this organization")
        end
    end
  end

  defp normalize_rule_attrs(attrs) do
    attrs
    |> normalize_blank_ids()
    |> Map.update("filter_city", nil, &normalize_optional_string/1)
  end

  defp normalize_optional_string(value) when value in ["", nil], do: nil
  defp normalize_optional_string(value) when is_binary(value), do: String.trim(value)
  defp normalize_optional_string(value), do: value

  defp normalize_blank_ids(attrs) do
    Map.new(attrs, fn
      {key, ""} -> {key, nil}
      pair -> pair
    end)
  end

  defp stringify_attrs(attrs) when is_map(attrs) do
    Map.new(attrs, fn {key, value} -> {to_string(key), value} end)
  end

  defp downcase(value) when is_binary(value), do: String.downcase(value)
  defp downcase(_value), do: nil
end
