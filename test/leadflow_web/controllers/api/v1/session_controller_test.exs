defmodule LeadFlowWeb.API.V1.SessionControllerTest do
  use LeadFlowWeb.ConnCase, async: true

  test "telecaller can log in, fetch me, update availability, and log out", %{conn: conn} do
    user = user_fixture(%{"role" => "telecaller", "available" => false})

    conn = post(conn, ~p"/api/v1/sessions", %{email: user.email, password: "password123"})

    assert %{"data" => %{"token" => token, "user" => %{"role" => "telecaller"}}} =
             json_response(conn, 201)

    conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{token}")
      |> get(~p"/api/v1/me")

    assert %{"data" => %{"id" => id, "organization_id" => org_id}} = json_response(conn, 200)
    assert id == user.id
    assert org_id == user.organization_id

    conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{token}")
      |> patch(~p"/api/v1/me/availability", %{available: true})

    assert %{"data" => %{"available" => true}} = json_response(conn, 200)

    conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{token}")
      |> delete(~p"/api/v1/sessions")

    assert response(conn, 204)
  end

  test "rejects missing api token", %{conn: conn} do
    conn = get(conn, ~p"/api/v1/me")
    assert %{"errors" => %{"code" => "unauthorized"}} = json_response(conn, 401)
  end
end
