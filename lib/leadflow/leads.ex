defmodule LeadFlow.Leads do
  @moduledoc "Tenant-scoped lead intake, notes, stage history, and custom fields."

  import Ecto.Query

  alias Ecto.Multi

  alias LeadFlow.Leads.{
    Campaign,
    CustomFieldDefinition,
    CustomFieldValue,
    Lead,
    LeadImport,
    LeadNote,
    LeadSource,
    LeadStageChange
  }

  alias LeadFlow.Accounts.{Team, TeamMember, User}
  alias LeadFlow.Leads.CSVImport
  alias LeadFlow.Pipelines
  alias LeadFlow.Pipelines.PipelineStage
  alias LeadFlow.Repo

  def list_leads(organization_id, opts \\ []) do
    Lead
    |> where([l], l.organization_id == ^organization_id)
    |> filter_leads(opts)
    |> preload([:pipeline_stage, :lead_source, :campaign, :assigned_user, :assigned_team])
    |> order_by([l], desc: l.inserted_at)
    |> offset(^Keyword.get(opts, :offset, 0))
    |> limit(^Keyword.get(opts, :limit, 100))
    |> Repo.all()
  end

  def count_leads(organization_id, opts \\ []) do
    Lead
    |> where([l], l.organization_id == ^organization_id)
    |> filter_leads(opts)
    |> Repo.aggregate(:count, :id)
  end

  def get_lead!(organization_id, id) do
    organization_id
    |> lead_query(id)
    |> Repo.one!()
  end

  def get_lead(organization_id, id) do
    organization_id
    |> lead_query(id)
    |> Repo.one()
  end

  defp lead_query(organization_id, id) do
    Lead
    |> where([l], l.organization_id == ^organization_id and l.id == ^id)
    |> preload([
      :pipeline,
      :pipeline_stage,
      :lead_source,
      :campaign,
      :assigned_user,
      :assigned_team,
      notes: [:author_user],
      stage_changes: [:from_stage, :to_stage, :changed_by_user]
    ])
  end

  def create_lead(organization_id, attrs, actor \\ nil) do
    pipeline = Pipelines.get_default_pipeline!(organization_id)

    first_stage =
      Enum.find(pipeline.stages, &(&1.active && &1.category == "new")) ||
        List.first(pipeline.stages)

    attrs =
      attrs
      |> stringify_attrs()
      |> Map.drop(["organization_id", "pipeline_id", "pipeline_stage_id", "last_activity_at"])
      |> Map.put("organization_id", organization_id)
      |> Map.put("pipeline_id", pipeline.id)
      |> Map.put("pipeline_stage_id", first_stage.id)
      |> Map.put("last_activity_at", DateTime.utc_now(:second))

    Multi.new()
    |> Multi.insert(:lead, lead_changeset(%Lead{}, attrs, organization_id))
    |> Multi.insert(:stage_change, fn %{lead: lead} ->
      LeadStageChange.changeset(%LeadStageChange{}, %{
        organization_id: organization_id,
        lead_id: lead.id,
        to_stage_id: lead.pipeline_stage_id,
        changed_by_user_id: actor && actor.id
      })
    end)
    |> Repo.transaction()
    |> case do
      {:ok, %{lead: lead}} ->
        lead = get_lead!(organization_id, lead.id)
        maybe_auto_assign_lead(lead)
        {:ok, get_lead!(organization_id, lead.id)}

      {:error, _step, changeset, _changes} ->
        {:error, changeset}
    end
  end

  def update_lead(%Lead{} = lead, attrs) do
    attrs =
      attrs
      |> stringify_attrs()
      |> Map.drop([
        "organization_id",
        "pipeline_id",
        "pipeline_stage_id",
        "assigned_user_id",
        "assigned_team_id",
        "last_activity_at"
      ])

    lead |> lead_changeset(attrs, lead.organization_id) |> Repo.update()
  end

  def assign_lead(%Lead{} = lead, attrs, _actor \\ nil) do
    attrs =
      attrs
      |> stringify_attrs()
      |> Map.take(["assigned_user_id", "assigned_team_id"])
      |> normalize_blank_ids()

    lead
    |> lead_changeset(attrs, lead.organization_id)
    |> Repo.update()
  end

  def change_lead(%Lead{} = lead, attrs \\ %{}), do: Lead.changeset(lead, attrs)
  def change_new_lead(attrs \\ %{}), do: Lead.changeset(%Lead{}, attrs)

  def move_lead_to_stage(%Lead{} = lead, stage_id, actor \\ nil) do
    stage =
      Repo.get_by!(PipelineStage,
        id: stage_id,
        organization_id: lead.organization_id,
        pipeline_id: lead.pipeline_id
      )

    Multi.new()
    |> Multi.update(
      :lead,
      Lead.changeset(lead, %{
        pipeline_stage_id: stage.id,
        last_activity_at: DateTime.utc_now(:second)
      })
    )
    |> Multi.insert(
      :stage_change,
      LeadStageChange.changeset(%LeadStageChange{}, %{
        organization_id: lead.organization_id,
        lead_id: lead.id,
        from_stage_id: lead.pipeline_stage_id,
        to_stage_id: stage.id,
        changed_by_user_id: actor && actor.id
      })
    )
    |> Repo.transaction()
    |> case do
      {:ok, %{lead: lead}} -> {:ok, get_lead!(lead.organization_id, lead.id)}
      {:error, _step, changeset, _changes} -> {:error, changeset}
    end
  end

  def create_note(%Lead{} = lead, actor, attrs) do
    attrs =
      attrs
      |> Map.put("organization_id", lead.organization_id)
      |> Map.put("lead_id", lead.id)
      |> Map.put("author_user_id", actor.id)

    %LeadNote{} |> LeadNote.changeset(attrs) |> Repo.insert()
  end

  def list_sources(organization_id),
    do:
      Repo.all(
        from s in LeadSource, where: s.organization_id == ^organization_id, order_by: s.name
      )

  def create_source(organization_id, attrs),
    do:
      %LeadSource{}
      |> LeadSource.changeset(Map.put(attrs, "organization_id", organization_id))
      |> Repo.insert()

  def change_source(attrs \\ %{}), do: LeadSource.changeset(%LeadSource{}, attrs)

  def list_campaigns(organization_id),
    do:
      Repo.all(
        from c in Campaign,
          where: c.organization_id == ^organization_id,
          preload: [:lead_source],
          order_by: c.name
      )

  def create_campaign(organization_id, attrs),
    do:
      %Campaign{}
      |> Campaign.changeset(
        attrs
        |> stringify_attrs()
        |> Map.put("organization_id", organization_id)
      )
      |> validate_tenant_id(:lead_source_id, LeadSource, organization_id)
      |> Repo.insert()

  def change_campaign(attrs \\ %{}), do: Campaign.changeset(%Campaign{}, attrs)

  def list_custom_field_definitions(organization_id) do
    CustomFieldDefinition
    |> where([d], d.organization_id == ^organization_id)
    |> order_by([d], asc: d.position, asc: d.name)
    |> Repo.all()
  end

  def list_imports(organization_id) do
    LeadImport
    |> where([i], i.organization_id == ^organization_id)
    |> order_by([i], desc: i.inserted_at)
    |> limit(20)
    |> Repo.all()
  end

  def get_import!(organization_id, id) do
    Repo.get_by!(LeadImport, id: id, organization_id: organization_id)
  end

  def preview_lead_import(organization_id, actor, filename, content, mapping) do
    with {:ok, parsed} <- CSVImport.parse(content) do
      mapping = normalize_mapping(mapping)
      preview_rows = build_preview_rows(organization_id, parsed.rows, mapping)
      counts = count_preview_rows(preview_rows)

      %LeadImport{}
      |> LeadImport.changeset(
        Map.merge(counts, %{
          "organization_id" => organization_id,
          "created_by_user_id" => actor.id,
          "filename" => filename || "leads.csv",
          "status" => "previewed",
          "column_mapping" => mapping,
          "preview_rows" => %{
            "headers" => parsed.headers,
            "rows" => Enum.map(preview_rows, &stringify_map/1)
          }
        })
      )
      |> Repo.insert()
    else
      {:error, reason} ->
        {:error,
         Ecto.Changeset.add_error(LeadImport.changeset(%LeadImport{}, %{}), :filename, reason)}
    end
  end

  def import_previewed_leads(%LeadImport{status: "previewed"} = import, actor) do
    rows = get_in(import.preview_rows, ["rows"]) || []

    Repo.transaction(fn ->
      imported_rows =
        Enum.reduce(rows, 0, fn row, count ->
          if row["status"] == "valid" do
            case create_lead(import.organization_id, row["attrs"], actor) do
              {:ok, _lead} -> count + 1
              {:error, _changeset} -> count
            end
          else
            count
          end
        end)

      {:ok, import} =
        import
        |> LeadImport.changeset(%{
          "status" => "imported",
          "imported_rows" => imported_rows
        })
        |> Repo.update()

      import
    end)
    |> unwrap_transaction()
  end

  def import_previewed_leads(%LeadImport{} = import, _actor), do: {:ok, import}

  def create_custom_field_definition(organization_id, attrs) do
    %CustomFieldDefinition{}
    |> CustomFieldDefinition.changeset(Map.put(attrs, "organization_id", organization_id))
    |> Repo.insert()
  end

  def change_custom_field_definition(attrs \\ %{}) do
    CustomFieldDefinition.changeset(%CustomFieldDefinition{}, attrs)
  end

  def list_custom_field_values(%Lead{} = lead) do
    values =
      CustomFieldValue
      |> where([v], v.organization_id == ^lead.organization_id and v.lead_id == ^lead.id)
      |> Repo.all()
      |> Map.new(&{&1.field_definition_id, &1.value})

    lead.organization_id
    |> list_custom_field_definitions()
    |> Enum.map(fn definition -> {definition, Map.get(values, definition.id, "")} end)
  end

  def upsert_custom_field_value(%Lead{} = lead, %CustomFieldDefinition{} = definition, value) do
    attrs = %{
      organization_id: lead.organization_id,
      lead_id: lead.id,
      field_definition_id: definition.id,
      value: value
    }

    changeset =
      %CustomFieldValue{}
      |> CustomFieldValue.changeset(attrs)
      |> validate_custom_field_tenant(lead, definition)
      |> validate_custom_field_value(definition)

    %CustomFieldValue{}
    |> then(fn _ -> changeset end)
    |> Repo.insert(
      on_conflict: [set: [value: value, updated_at: DateTime.utc_now(:second)]],
      conflict_target: [:organization_id, :lead_id, :field_definition_id]
    )
  end

  def save_custom_field_values(%Lead{} = lead, values) when is_map(values) do
    Repo.transaction(fn ->
      lead.organization_id
      |> list_custom_field_definitions()
      |> Enum.reduce([], fn definition, acc ->
        case upsert_custom_field_value(lead, definition, Map.get(values, definition.id, "")) do
          {:ok, value} -> [value | acc]
          {:error, changeset} -> Repo.rollback(changeset)
        end
      end)
    end)
  end

  def duplicate_exists?(organization_id, attrs) do
    phone = Map.get(attrs, "phone") || Map.get(attrs, :phone)
    email = Map.get(attrs, "email") || Map.get(attrs, :email)

    Lead
    |> where([l], l.organization_id == ^organization_id)
    |> then(fn query ->
      cond do
        is_binary(phone) && phone != "" && is_binary(email) && email != "" ->
          where(query, [l], l.phone == ^phone or l.email == ^email)

        is_binary(phone) && phone != "" ->
          where(query, [l], l.phone == ^phone)

        is_binary(email) && email != "" ->
          where(query, [l], l.email == ^email)

        true ->
          where(query, [l], false)
      end
    end)
    |> Repo.exists?()
  end

  defp filter_leads(query, opts) do
    Enum.reduce(opts, query, fn
      {:stage_id, stage_id}, query when is_binary(stage_id) ->
        where(query, [l], l.pipeline_stage_id == ^stage_id)

      {:assigned_user_id, user_id}, query when is_binary(user_id) ->
        where(query, [l], l.assigned_user_id == ^user_id)

      {:source_id, source_id}, query when is_binary(source_id) ->
        where(query, [l], l.lead_source_id == ^source_id)

      {:campaign_id, campaign_id}, query when is_binary(campaign_id) and campaign_id != "" ->
        where(query, [l], l.campaign_id == ^campaign_id)

      {:team_id, team_id}, query when is_binary(team_id) and team_id != "" ->
        where(query, [l], l.assigned_team_id == ^team_id)

      {:from_date, date}, query when is_binary(date) and date != "" ->
        with {:ok, date} <- Date.from_iso8601(date),
             {:ok, from} <- DateTime.new(date, ~T[00:00:00], "Etc/UTC") do
          where(query, [l], l.inserted_at >= ^from)
        else
          _ -> query
        end

      {:to_date, date}, query when is_binary(date) and date != "" ->
        with {:ok, date} <- Date.from_iso8601(date),
             {:ok, to} <- DateTime.new(date, ~T[23:59:59], "Etc/UTC") do
          where(query, [l], l.inserted_at <= ^to)
        else
          _ -> query
        end

      {:search, term}, query when is_binary(term) and term != "" ->
        like = "%#{term}%"
        where(query, [l], ilike(l.name, ^like) or ilike(l.phone, ^like) or ilike(l.email, ^like))

      _, query ->
        query
    end)
  end

  defp lead_changeset(%Lead{} = lead, attrs, organization_id) do
    lead
    |> Lead.changeset(attrs)
    |> validate_lead_associations(organization_id)
    |> validate_assigned_user_in_team()
  end

  defp validate_lead_associations(changeset, organization_id) do
    changeset
    |> validate_tenant_id(:lead_source_id, LeadSource, organization_id)
    |> validate_tenant_id(:campaign_id, Campaign, organization_id)
    |> validate_tenant_id(:assigned_user_id, User, organization_id)
    |> validate_tenant_id(:assigned_team_id, Team, organization_id)
    |> validate_tenant_id(:pipeline_id, LeadFlow.Pipelines.Pipeline, organization_id)
    |> validate_pipeline_stage_id(organization_id)
  end

  defp validate_tenant_id(changeset, field, schema, organization_id) do
    case Ecto.Changeset.get_field(changeset, field) do
      nil ->
        changeset

      id ->
        if tenant_record_exists?(schema, organization_id, id) do
          changeset
        else
          Ecto.Changeset.add_error(changeset, field, "does not belong to this organization")
        end
    end
  end

  defp validate_pipeline_stage_id(changeset, organization_id) do
    stage_id = Ecto.Changeset.get_field(changeset, :pipeline_stage_id)
    pipeline_id = Ecto.Changeset.get_field(changeset, :pipeline_id)

    cond do
      is_nil(stage_id) ->
        changeset

      tenant_stage_exists?(organization_id, pipeline_id, stage_id) ->
        changeset

      true ->
        Ecto.Changeset.add_error(
          changeset,
          :pipeline_stage_id,
          "does not belong to this organization and pipeline"
        )
    end
  end

  defp tenant_record_exists?(schema, organization_id, id) do
    Repo.exists?(
      from record in schema,
        where: record.organization_id == ^organization_id and record.id == ^id
    )
  end

  defp tenant_stage_exists?(organization_id, pipeline_id, stage_id) do
    Repo.exists?(
      from stage in PipelineStage,
        where:
          stage.organization_id == ^organization_id and stage.pipeline_id == ^pipeline_id and
            stage.id == ^stage_id
    )
  end

  defp validate_custom_field_tenant(changeset, lead, definition) do
    cond do
      definition.organization_id != lead.organization_id ->
        Ecto.Changeset.add_error(
          changeset,
          :field_definition_id,
          "does not belong to this organization"
        )

      true ->
        changeset
    end
  end

  defp validate_custom_field_value(changeset, definition) do
    value = Ecto.Changeset.get_field(changeset, :value)

    cond do
      definition.required && blank?(value) ->
        Ecto.Changeset.add_error(changeset, :value, "can't be blank")

      blank?(value) ->
        changeset

      definition.field_type == "number" && !valid_number?(value) ->
        Ecto.Changeset.add_error(changeset, :value, "must be a number")

      definition.field_type == "date" && !valid_date?(value) ->
        Ecto.Changeset.add_error(changeset, :value, "must be an ISO 8601 date")

      definition.field_type == "boolean" && !valid_boolean?(value) ->
        Ecto.Changeset.add_error(changeset, :value, "must be true or false")

      true ->
        changeset
    end
  end

  defp blank?(value), do: value in [nil, ""]

  defp valid_number?(value) when is_number(value), do: true

  defp valid_number?(value) when is_binary(value) do
    case Float.parse(value) do
      {_number, ""} -> true
      _ -> false
    end
  end

  defp valid_number?(_value), do: false

  defp valid_date?(value) when is_binary(value),
    do: match?({:ok, _date}, Date.from_iso8601(value))

  defp valid_date?(_value), do: false

  defp valid_boolean?(value), do: value in ["true", "false", true, false, "1", "0"]

  defp stringify_attrs(attrs) when is_map(attrs) do
    Map.new(attrs, fn {key, value} -> {to_string(key), value} end)
  end

  defp normalize_blank_ids(attrs) do
    Map.new(attrs, fn
      {key, ""} -> {key, nil}
      pair -> pair
    end)
  end

  defp validate_assigned_user_in_team(changeset) do
    user_id = Ecto.Changeset.get_field(changeset, :assigned_user_id)
    team_id = Ecto.Changeset.get_field(changeset, :assigned_team_id)
    organization_id = Ecto.Changeset.get_field(changeset, :organization_id)

    cond do
      is_nil(user_id) || is_nil(team_id) ->
        changeset

      Repo.exists?(
        from tm in TeamMember,
          where:
            tm.organization_id == ^organization_id and tm.team_id == ^team_id and
                tm.user_id == ^user_id
      ) ->
        changeset

      true ->
        Ecto.Changeset.add_error(changeset, :assigned_user_id, "is not a member of this team")
    end
  end

  defp normalize_mapping(mapping) when is_map(mapping) do
    mapping
    |> stringify_attrs()
    |> Enum.reject(fn {_field, header} -> header in [nil, ""] end)
    |> Map.new()
  end

  defp build_preview_rows(organization_id, rows, mapping) do
    rows
    |> Enum.with_index(2)
    |> Enum.map(fn {row, row_number} ->
      attrs = attrs_from_import_row(row, mapping)
      errors = validate_import_attrs(attrs)
      duplicate? = errors == [] && duplicate_exists?(organization_id, attrs)

      status =
        cond do
          errors != [] -> "invalid"
          duplicate? -> "duplicate"
          true -> "valid"
        end

      %{
        row_number: row_number,
        status: status,
        errors: errors,
        attrs: attrs
      }
    end)
  end

  defp attrs_from_import_row(row, mapping) do
    %{
      "name" => mapped_value(row, mapping, "name"),
      "phone" => mapped_value(row, mapping, "phone"),
      "email" => mapped_value(row, mapping, "email"),
      "company" => mapped_value(row, mapping, "company"),
      "city" => mapped_value(row, mapping, "city"),
      "priority" => mapped_value(row, mapping, "priority") || "normal"
    }
    |> Enum.reject(fn {_key, value} -> value in [nil, ""] end)
    |> Map.new()
  end

  defp mapped_value(row, mapping, field) do
    case Map.get(mapping, field) do
      nil -> nil
      header -> row |> Map.get(header, "") |> String.trim()
    end
  end

  defp validate_import_attrs(attrs) do
    []
    |> maybe_add_error(blank?(attrs["name"]), "name is required")
    |> maybe_add_error(
      blank?(attrs["phone"]) && blank?(attrs["email"]),
      "phone or email is required"
    )
  end

  defp maybe_add_error(errors, true, error), do: [error | errors]
  defp maybe_add_error(errors, false, _error), do: errors

  defp count_preview_rows(rows) do
    %{
      "total_rows" => length(rows),
      "valid_rows" => Enum.count(rows, &(&1.status == "valid")),
      "duplicate_rows" => Enum.count(rows, &(&1.status == "duplicate")),
      "invalid_rows" => Enum.count(rows, &(&1.status == "invalid")),
      "imported_rows" => 0
    }
  end

  defp stringify_map(map) when is_map(map) do
    Map.new(map, fn
      {key, value} when is_atom(key) -> {to_string(key), stringify_map_value(value)}
      {key, value} -> {key, stringify_map_value(value)}
    end)
  end

  defp stringify_map_value(value) when is_map(value), do: stringify_map(value)
  defp stringify_map_value(value), do: value

  defp unwrap_transaction({:ok, value}), do: {:ok, value}
  defp unwrap_transaction({:error, value}), do: {:error, value}

  defp maybe_auto_assign_lead(%Lead{} = lead) do
    case LeadFlow.Assignments.assign_lead(lead,
           reason: "Assigned automatically after lead creation."
         ) do
      {:ok, _assignment} -> :ok
      {:error, _reason} -> :ok
    end
  end
end
