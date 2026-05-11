defmodule LeadFlow.Leads.Campaign do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "campaigns" do
    field :name, :string
    field :active, :boolean, default: true

    belongs_to :organization, LeadFlow.Accounts.Organization
    belongs_to :lead_source, LeadFlow.Leads.LeadSource
    timestamps(type: :utc_datetime)
  end

  def changeset(campaign, attrs) do
    campaign
    |> cast(attrs, [:organization_id, :lead_source_id, :name, :active])
    |> validate_required([:organization_id, :name])
    |> unique_constraint(:name, name: :campaigns_organization_id_name_index)
  end
end
