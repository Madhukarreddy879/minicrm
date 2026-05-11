# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
#
# This configuration file is loaded before any dependency and
# is restricted to this project.

# General application configuration
import Config

config :leadflow,
  namespace: LeadFlow,
  ecto_repos: [LeadFlow.Repo],
  generators: [timestamp_type: :utc_datetime]

# Configure the endpoint
config :leadflow, LeadFlowWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: LeadFlowWeb.ErrorHTML, json: LeadFlowWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: LeadFlow.PubSub,
  live_view: [signing_salt: "x1B34VVm"]

# Configure the mailer
#
# By default it uses the "Local" adapter which stores the emails
# locally. You can see the emails in your browser, at "/dev/mailbox".
#
# For production it's recommended to configure a different adapter
# at the `config/runtime.exs`.
config :leadflow, LeadFlow.Mailer, adapter: Swoosh.Adapters.Local

# Local-first durable background jobs for assignment notifications, integration
# retries, follow-up reminders, and analytics refreshes.
config :leadflow, Oban,
  repo: LeadFlow.Repo,
  queues: [
    default: 10,
    notifications: 10,
    integrations: 5,
    analytics: 2
  ]

# Configure esbuild (the version is required)
config :esbuild,
  version: "0.25.4",
  leadflow: [
    args:
      ~w(js/app.js --bundle --target=es2022 --outdir=../priv/static/assets/js --external:/fonts/* --external:/images/* --alias:@=.),
    cd: Path.expand("../assets", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ]

# Configure tailwind (the version is required)
config :tailwind,
  version: "4.1.12",
  leadflow: [
    args: ~w(
      --input=assets/css/app.css
      --output=priv/static/assets/css/app.css
    ),
    cd: Path.expand("..", __DIR__)
  ]

# Configure Elixir's Logger
config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
