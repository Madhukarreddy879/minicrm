defmodule LeadFlowWeb.PageControllerTest do
  use LeadFlowWeb.ConnCase

  test "GET / redirects anonymous users to login", %{conn: conn} do
    conn = get(conn, ~p"/")
    assert redirected_to(conn) == ~p"/log_in"
  end
end
