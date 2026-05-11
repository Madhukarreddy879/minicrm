defmodule LeadFlowWeb.API.V1.MeController do
  use LeadFlowWeb, :controller

  alias LeadFlow.Accounts

  action_fallback LeadFlowWeb.API.V1.FallbackController

  def show(conn, _params), do: json(conn, %{data: user_json(conn.assigns.current_user)})

  def update_availability(conn, %{"available" => available}) do
    with {:ok, user} <-
           Accounts.update_availability(conn.assigns.current_user, %{available: available}) do
      json(conn, %{data: user_json(user)})
    end
  end

  defp user_json(user) do
    %{
      id: user.id,
      organization_id: user.organization_id,
      name: user.name,
      email: user.email,
      role: user.role,
      available: user.available
    }
  end
end
