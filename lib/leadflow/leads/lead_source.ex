defmodule LeadFlow.Leads.LeadSource do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "lead_sources" do
    field :name, :string
    field :kind, :string, default: "manual"
    field :active, :boolean, default: true

    belongs_to :organization, LeadFlow.Accounts.Organization
    timestamps(type: :utc_datetime)
  end

  def changeset(source, attrs) do
    source
    |> cast(attrs, [:organization_id, :name, :kind, :active])
    |> validate_required([:organization_id, :name, :kind])
    |> unique_constraint(:name, name: :lead_sources_organization_id_name_index)
  end
end
