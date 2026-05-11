defmodule LeadFlow.Audit.AuditLog do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "audit_logs" do
    field :action, :string
    field :entity_type, :string
    field :entity_id, :binary_id
    field :metadata, :map, default: %{}

    belongs_to :organization, LeadFlow.Accounts.Organization
    belongs_to :actor_user, LeadFlow.Accounts.User

    timestamps(updated_at: false, type: :utc_datetime)
  end

  def changeset(log, attrs) do
    log
    |> cast(attrs, [
      :organization_id,
      :actor_user_id,
      :action,
      :entity_type,
      :entity_id,
      :metadata
    ])
    |> validate_required([:organization_id, :action, :entity_type])
  end
end
