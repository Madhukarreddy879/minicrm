defmodule LeadFlow.Leads.CustomFieldDefinition do
  use Ecto.Schema
  import Ecto.Changeset

  @types ~w(text number date boolean select)

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "lead_custom_field_definitions" do
    field :name, :string
    field :key, :string
    field :field_type, :string, default: "text"
    field :required, :boolean, default: false
    field :active, :boolean, default: true
    field :position, :integer, default: 0

    belongs_to :organization, LeadFlow.Accounts.Organization
    timestamps(type: :utc_datetime)
  end

  def types, do: @types

  def changeset(definition, attrs) do
    definition
    |> cast(attrs, [:organization_id, :name, :key, :field_type, :required, :active, :position])
    |> validate_required([:organization_id, :name, :key, :field_type])
    |> update_change(:key, &slugify/1)
    |> validate_inclusion(:field_type, @types)
    |> unique_constraint(:key, name: :lead_custom_field_definitions_organization_id_key_index)
  end

  defp slugify(nil), do: nil

  defp slugify(value),
    do: value |> String.downcase() |> String.replace(~r/[^a-z0-9]+/, "_") |> String.trim("_")
end
