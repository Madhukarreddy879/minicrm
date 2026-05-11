defmodule LeadFlowWeb.UserAuth do
  use LeadFlowWeb, :verified_routes

  import Phoenix.Controller
  import Plug.Conn

  alias LeadFlow.Accounts

  @session_key :user_token

  def init(action), do: action
  def call(conn, :fetch_current_user), do: fetch_current_user(conn, [])
  def call(conn, :require_authenticated_user), do: require_authenticated_user(conn, [])
  def call(conn, :require_admin_user), do: require_admin_user(conn, [])

  def log_in_user(conn, user, params \\ %{}) do
    token = Accounts.generate_user_session_token(user)
    return_to = get_session(conn, :user_return_to)

    conn
    |> renew_session()
    |> put_session(@session_key, token)
    |> maybe_write_remember_me_cookie(token, params)
    |> redirect(to: return_to || ~p"/dashboard")
  end

  def log_out_user(conn) do
    if token = get_session(conn, @session_key), do: Accounts.delete_session_token(token)

    conn
    |> renew_session()
    |> delete_resp_cookie("_leadflow_web_user_remember_me")
    |> redirect(to: ~p"/log_in")
  end

  def fetch_current_user(conn, _opts) do
    {user_token, conn} = ensure_user_token(conn)
    user = user_token && Accounts.get_user_by_session_token(user_token)
    assign(conn, :current_user, user)
  end

  def require_authenticated_user(conn, _opts) do
    if conn.assigns[:current_user] do
      conn
    else
      conn
      |> put_session(:user_return_to, current_path(conn))
      |> put_flash(:error, "You must log in to access LeadFlow.")
      |> redirect(to: ~p"/log_in")
      |> halt()
    end
  end

  def require_admin_user(conn, _opts) do
    user = conn.assigns[:current_user]

    if user && user.role in ["owner", "admin", "manager"] do
      conn
    else
      conn
      |> put_flash(:error, "You do not have permission to manage this area.")
      |> redirect(to: ~p"/dashboard")
      |> halt()
    end
  end

  def on_mount(:mount_current_user, _params, session, socket) do
    user = session["user_token"] && Accounts.get_user_by_session_token(session["user_token"])
    {:cont, Phoenix.Component.assign(socket, :current_user, user)}
  end

  def on_mount(:ensure_authenticated, _params, session, socket) do
    user = session["user_token"] && Accounts.get_user_by_session_token(session["user_token"])

    if user do
      {:cont, Phoenix.Component.assign(socket, :current_user, user)}
    else
      socket =
        socket
        |> Phoenix.LiveView.put_flash(:error, "You must log in to access LeadFlow.")
        |> Phoenix.LiveView.redirect(to: ~p"/log_in")

      {:halt, socket}
    end
  end

  def on_mount(:ensure_admin, _params, session, socket) do
    user = session["user_token"] && Accounts.get_user_by_session_token(session["user_token"])

    if user && user.role in ["owner", "admin", "manager"] do
      {:cont, Phoenix.Component.assign(socket, :current_user, user)}
    else
      socket =
        socket
        |> Phoenix.LiveView.put_flash(:error, "You do not have permission to manage this area.")
        |> Phoenix.LiveView.redirect(to: ~p"/dashboard")

      {:halt, socket}
    end
  end

  defp ensure_user_token(conn) do
    if token = get_session(conn, @session_key) do
      {token, conn}
    else
      conn = fetch_cookies(conn, signed: ["_leadflow_web_user_remember_me"])

      if token = conn.cookies["_leadflow_web_user_remember_me"] do
        {token, put_session(conn, @session_key, token)}
      else
        {nil, conn}
      end
    end
  end

  defp maybe_write_remember_me_cookie(conn, token, %{"remember_me" => "true"}) do
    put_resp_cookie(conn, "_leadflow_web_user_remember_me", token,
      sign: true,
      max_age: 60 * 60 * 24 * 60,
      same_site: "Lax"
    )
  end

  defp maybe_write_remember_me_cookie(conn, _token, _params), do: conn

  defp renew_session(conn) do
    conn
    |> configure_session(renew: true)
    |> clear_session()
  end
end
