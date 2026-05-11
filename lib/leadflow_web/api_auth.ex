defmodule LeadFlowWeb.APIAuth do
  import Plug.Conn

  alias LeadFlow.Accounts

  def init(action), do: action
  def call(conn, :fetch_api_user), do: fetch_api_user(conn, [])
  def call(conn, :require_api_user), do: require_api_user(conn, [])

  def fetch_api_user(conn, _opts) do
    case get_bearer_token(conn) do
      nil -> assign(conn, :current_user, nil)
      token -> assign(conn, :current_user, Accounts.get_user_by_api_token(token))
    end
  end

  def require_api_user(conn, _opts) do
    if conn.assigns[:current_user] do
      conn
    else
      conn
      |> put_resp_content_type("application/json")
      |> send_resp(
        401,
        Jason.encode!(%{errors: %{message: "Unauthorized", code: "unauthorized"}})
      )
      |> halt()
    end
  end

  defp get_bearer_token(conn) do
    conn
    |> get_req_header("authorization")
    |> List.first()
    |> case do
      "Bearer " <> token -> token
      _ -> nil
    end
  end
end
