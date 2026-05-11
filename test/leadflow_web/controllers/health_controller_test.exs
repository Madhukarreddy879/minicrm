defmodule LeadFlowWeb.HealthControllerTest do
  use LeadFlowWeb.ConnCase, async: true

  test "serves browser and API health endpoints", %{conn: conn} do
    conn = get(conn, ~p"/health")
    assert response(conn, 200) == "ok"

    conn = build_conn() |> get(~p"/api/v1/health")
    assert %{"data" => %{"status" => "ok"}} = json_response(conn, 200)
  end
end
