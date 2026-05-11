defmodule LeadFlowWeb.API.V1.LeadControllerTest do
  use LeadFlowWeb.ConnCase, async: true

  alias LeadFlow.Leads
  alias LeadFlow.Pipelines

  setup do
    user = user_fixture(%{"role" => "telecaller", "available" => true})
    token = LeadFlow.Accounts.generate_api_token(user)
    conn = build_conn() |> put_req_header("authorization", "Bearer #{token}")
    %{conn: conn, user: user, token: token}
  end

  test "assigned leads endpoint returns only caller assigned leads with pagination meta", %{
    conn: conn,
    user: user
  } do
    {:ok, lead} =
      Leads.create_lead(
        user.organization_id,
        %{"name" => "Assigned", "assigned_user_id" => user.id},
        user
      )

    {:ok, _other} = Leads.create_lead(user.organization_id, %{"name" => "Unassigned"}, user)

    conn = get(conn, ~p"/api/v1/leads/assigned", %{page: 1, per_page: 1})

    assert %{
             "data" => [%{"id" => id, "assigned_user" => %{"id" => assigned_user_id}}],
             "meta" => %{"page" => 1, "per_page" => 1, "total" => 1, "total_pages" => 1}
           } = json_response(conn, 200)

    assert id == lead.id
    assert assigned_user_id == user.id
  end

  test "telecallers can only open assigned leads", %{conn: conn, user: user, token: token} do
    {:ok, assigned} =
      Leads.create_lead(
        user.organization_id,
        %{"name" => "Assigned detail", "assigned_user_id" => user.id},
        user
      )

    {:ok, unassigned} = Leads.create_lead(user.organization_id, %{"name" => "Private"}, user)

    conn = get(conn, ~p"/api/v1/leads/#{assigned.id}")
    assert %{"data" => %{"id" => id}} = json_response(conn, 200)
    assert id == assigned.id

    conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{token}")
      |> get(~p"/api/v1/leads/#{unassigned.id}")

    assert %{"errors" => %{"code" => "forbidden"}} = json_response(conn, 403)
  end

  test "managers can open tenant leads even when unassigned", %{conn: _conn} do
    manager = user_fixture(%{"role" => "manager"})
    token = LeadFlow.Accounts.generate_api_token(manager)
    {:ok, lead} = Leads.create_lead(manager.organization_id, %{"name" => "Manager Lead"}, manager)

    conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{token}")
      |> get(~p"/api/v1/leads/#{lead.id}")

    assert %{"data" => %{"id" => id}} = json_response(conn, 200)
    assert id == lead.id
  end

  test "show lead, update stage, and add note", %{conn: conn, user: user, token: token} do
    {:ok, lead} =
      Leads.create_lead(
        user.organization_id,
        %{"name" => "API Lead", "assigned_user_id" => user.id},
        user
      )

    pipeline = Pipelines.get_default_pipeline!(user.organization_id)
    active_stage = Enum.find(pipeline.stages, &(&1.category == "active"))

    conn = get(conn, ~p"/api/v1/leads/#{lead.id}")

    assert %{
             "data" => %{
               "id" => id,
               "stage" => %{"category" => "new"},
               "pipeline" => %{"stages" => stages}
             }
           } =
             json_response(conn, 200)

    assert id == lead.id
    assert Enum.any?(stages, &(&1["id"] == active_stage.id))

    conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{token}")
      |> patch(~p"/api/v1/leads/#{lead.id}/stage", %{stage_id: active_stage.id})

    assert %{"data" => %{"stage" => %{"category" => "active"}}} = json_response(conn, 200)

    conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{token}")
      |> post(~p"/api/v1/leads/#{lead.id}/notes", %{body: "Called once"})

    assert %{"data" => %{"body" => "Called once"}} = json_response(conn, 201)
  end

  test "stage and note endpoints return consistent bad request errors", %{
    conn: conn,
    user: user,
    token: token
  } do
    {:ok, lead} =
      Leads.create_lead(
        user.organization_id,
        %{"name" => "Bad Request Lead", "assigned_user_id" => user.id},
        user
      )

    conn = patch(conn, ~p"/api/v1/leads/#{lead.id}/stage", %{})
    assert %{"errors" => %{"code" => "bad_request"}} = json_response(conn, 400)

    conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{token}")
      |> post(~p"/api/v1/leads/#{lead.id}/notes", %{})

    assert %{"errors" => %{"code" => "bad_request"}} = json_response(conn, 400)
  end
end
