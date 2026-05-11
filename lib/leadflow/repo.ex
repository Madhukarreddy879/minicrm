defmodule LeadFlow.Repo do
  use Ecto.Repo,
    otp_app: :leadflow,
    adapter: Ecto.Adapters.Postgres
end
