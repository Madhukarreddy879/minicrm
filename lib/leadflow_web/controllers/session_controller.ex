defmodule LeadFlowWeb.SessionController do
  use LeadFlowWeb, :controller

  alias LeadFlow.Accounts
  alias LeadFlowWeb.UserAuth

  def create(conn, %{"user" => %{"email" => email, "password" => password} = params}) do
    case Accounts.authenticate_user(email, password) do
      {:ok, user} ->
        conn
        |> put_flash(:info, "Welcome back, #{user.name}.")
        |> UserAuth.log_in_user(user, params)

      :error ->
        conn
        |> put_flash(:error, "Invalid email or password.")
        |> put_flash(:email, String.slice(email || "", 0, 160))
        |> redirect(to: ~p"/log_in")
    end
  end

  def delete(conn, _params), do: UserAuth.log_out_user(conn)
end
