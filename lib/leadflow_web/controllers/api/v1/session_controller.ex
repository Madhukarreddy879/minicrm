defmodule LeadFlowWeb.API.V1.SessionController do
  use LeadFlowWeb, :controller

  alias LeadFlow.Accounts

  action_fallback LeadFlowWeb.API.V1.FallbackController

  def create(conn, %{"email" => email, "password" => password}) do
    with {:ok, user} <- Accounts.authenticate_user(email, password) do
      token = Accounts.generate_api_token(user)

      conn
      |> put_status(:created)
      |> json(%{data: %{token: token, user: user_json(user)}})
    else
      :error -> {:error, :unauthorized}
    end
  end

  def delete(conn, _params) do
    with ["Bearer " <> token] <- get_req_header(conn, "authorization") do
      Accounts.delete_api_token(token)
    end

    send_resp(conn, :no_content, "")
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
