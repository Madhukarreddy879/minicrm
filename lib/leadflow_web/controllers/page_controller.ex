defmodule LeadFlowWeb.PageController do
  use LeadFlowWeb, :controller

  def home(conn, _params) do
    render(conn, :dashboard)
  end
end
