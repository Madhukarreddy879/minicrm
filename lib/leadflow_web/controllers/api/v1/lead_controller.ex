defmodule LeadFlowWeb.API.V1.LeadController do
  use LeadFlowWeb, :controller

  alias LeadFlow.Leads
  alias LeadFlow.Pipelines

  action_fallback LeadFlowWeb.API.V1.FallbackController

  def assigned(conn, params) do
    user = conn.assigns.current_user
    pagination = pagination_params(params)

    opts = [
      assigned_user_id: user.id,
      limit: pagination.per_page,
      offset: pagination.offset
    ]

    leads = Leads.list_leads(user.organization_id, opts)
    total = Leads.count_leads(user.organization_id, assigned_user_id: user.id)

    json(conn, %{
      data: Enum.map(leads, &lead_summary/1),
      meta: %{
        page: pagination.page,
        per_page: pagination.per_page,
        total: total,
        total_pages: total_pages(total, pagination.per_page)
      }
    })
  end

  def show(conn, %{"id" => id}) do
    user = conn.assigns.current_user

    with {:ok, lead} <- get_accessible_lead(user, id) do
      json(conn, %{data: lead_detail(lead)})
    end
  end

  def update_stage(conn, %{"id" => id, "stage_id" => stage_id}) do
    user = conn.assigns.current_user

    with {:ok, lead} <- get_accessible_lead(user, id),
         {:ok, lead} <- Leads.move_lead_to_stage(lead, stage_id, user) do
      json(conn, %{data: lead_detail(lead)})
    end
  end

  def update_stage(_conn, %{"id" => _id}), do: {:error, :bad_request}

  def create_note(conn, %{"id" => id, "body" => body}) do
    user = conn.assigns.current_user

    with {:ok, lead} <- get_accessible_lead(user, id),
         {:ok, note} <- Leads.create_note(lead, user, %{"body" => body}) do
      conn
      |> put_status(:created)
      |> json(%{data: %{id: note.id, body: note.body, inserted_at: note.inserted_at}})
    end
  end

  def create_note(_conn, %{"id" => _id}), do: {:error, :bad_request}

  defp get_accessible_lead(user, id) do
    case Leads.get_lead(user.organization_id, id) do
      nil ->
        {:error, :not_found}

      lead ->
        if can_access_lead?(user, lead), do: {:ok, lead}, else: {:error, :forbidden}
    end
  end

  defp can_access_lead?(user, lead) do
    user.role in ["owner", "admin", "manager"] || lead.assigned_user_id == user.id
  end

  defp lead_summary(lead) do
    %{
      id: lead.id,
      name: lead.name,
      phone: lead.phone,
      email: lead.email,
      company: lead.company,
      city: lead.city,
      priority: lead.priority,
      stage: %{
        id: lead.pipeline_stage.id,
        name: lead.pipeline_stage.name,
        category: lead.pipeline_stage.category
      },
      assigned_user:
        if(lead.assigned_user,
          do: %{id: lead.assigned_user.id, name: lead.assigned_user.name},
          else: nil
        ),
      assigned_team:
        if(lead.assigned_team,
          do: %{id: lead.assigned_team.id, name: lead.assigned_team.name},
          else: nil
        ),
      last_activity_at: lead.last_activity_at,
      inserted_at: lead.inserted_at
    }
  end

  defp lead_detail(lead) do
    pipeline = Pipelines.get_pipeline!(lead.organization_id, lead.pipeline_id)

    lead
    |> lead_summary()
    |> Map.merge(%{
      pipeline: %{
        id: pipeline.id,
        name: pipeline.name,
        stages:
          Enum.map(pipeline.stages, fn stage ->
            %{
              id: stage.id,
              name: stage.name,
              category: stage.category,
              position: stage.position
            }
          end)
      },
      source:
        if(lead.lead_source,
          do: %{id: lead.lead_source.id, name: lead.lead_source.name},
          else: nil
        ),
      campaign:
        if(lead.campaign, do: %{id: lead.campaign.id, name: lead.campaign.name}, else: nil),
      notes:
        Enum.map(
          lead.notes,
          &%{
            id: &1.id,
            body: &1.body,
            author_name: &1.author_user.name,
            inserted_at: &1.inserted_at
          }
        )
    })
  end

  defp pagination_params(params) do
    page = params |> Map.get("page", "1") |> parse_positive_integer(1) |> min(1_000)
    per_page = params |> Map.get("per_page", "25") |> parse_positive_integer(25) |> min(100)

    %{
      page: page,
      per_page: per_page,
      offset: (page - 1) * per_page
    }
  end

  defp parse_positive_integer(value, default) when is_binary(value) do
    case Integer.parse(value) do
      {integer, ""} when integer > 0 -> integer
      _ -> default
    end
  end

  defp parse_positive_integer(value, _default) when is_integer(value) and value > 0, do: value
  defp parse_positive_integer(_value, default), do: default

  defp total_pages(0, _per_page), do: 0
  defp total_pages(total, per_page), do: ceil(total / per_page)
end
