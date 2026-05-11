defmodule LeadFlowWeb.Router do
  use LeadFlowWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {LeadFlowWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug LeadFlowWeb.UserAuth, :fetch_current_user
  end

  pipeline :require_authenticated_user do
    plug LeadFlowWeb.UserAuth, :require_authenticated_user
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  pipeline :api_auth do
    plug LeadFlowWeb.APIAuth, :fetch_api_user
    plug LeadFlowWeb.APIAuth, :require_api_user
  end

  scope "/", LeadFlowWeb do
    pipe_through :browser

    live_session :public, on_mount: [{LeadFlowWeb.UserAuth, :mount_current_user}] do
      live "/log_in", AuthLive.Login, :new
    end

    post "/log_in", SessionController, :create
    delete "/log_out", SessionController, :delete
    get "/health", HealthController, :show
  end

  scope "/", LeadFlowWeb do
    pipe_through [:browser, :require_authenticated_user]

    get "/", PageController, :home
    get "/dashboard", PageController, :home

    live_session :authenticated, on_mount: [{LeadFlowWeb.UserAuth, :ensure_authenticated}] do
      live "/users", UsersLive.Index, :index
      live "/teams", TeamsLive.Index, :index
      live "/pipelines", PipelinesLive.Index, :index
      live "/leads", LeadsLive.Index, :index
      live "/leads/import", LeadsLive.Import, :index
      live "/leads/:id", LeadsLive.Show, :show
      live "/assignment-rules", AssignmentRulesLive.Index, :index
      live "/settings/custom-fields", SettingsLive.CustomFields, :index
      live "/settings/sources", SettingsLive.Sources, :index
    end
  end

  scope "/api/v1", LeadFlowWeb.API.V1 do
    pipe_through :api

    get "/health", HealthController, :show
    post "/sessions", SessionController, :create
    delete "/sessions", SessionController, :delete
  end

  scope "/api/v1", LeadFlowWeb.API.V1 do
    pipe_through [:api, :api_auth]

    get "/me", MeController, :show
    patch "/me/availability", MeController, :update_availability

    get "/leads/assigned", LeadController, :assigned
    get "/leads/:id", LeadController, :show
    patch "/leads/:id/stage", LeadController, :update_stage
    post "/leads/:id/notes", LeadController, :create_note
  end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:leadflow, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: LeadFlowWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end
end
