defmodule LeadFlow.Leads.CustomFieldValue do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "lead_custom_field_values" do
    field :value, :string

    belongs_to :organization, LeadFlow.Accounts.Organization
    belongs_to :lead, LeadFlow.Leads.Lead
    belongs_to :field_definition, LeadFlow.Leads.CustomFieldDefinition

    timestamps(type: :utc_datetime)
  end

  def changeset(value, attrs) do
    value
    |> cast(attrs, [:organization_id, :lead_id, :field_definition_id, :value])
    |> validate_required([:organization_id, :lead_id, :field_definition_id])
    |> unique_constraint(:field_definition_id,
      name: :lead_custom_field_values_organization_id_lead_id_field_definition_id_index
    )
  end
end
