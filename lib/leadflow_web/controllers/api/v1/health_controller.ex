defmodule LeadFlowWeb.API.V1.HealthController do
  use LeadFlowWeb, :controller

  def show(conn, _params) do
    json(conn, %{data: %{status: "ok"}})
  end
end
