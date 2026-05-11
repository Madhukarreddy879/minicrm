defmodule LeadFlow.Accounts.Organization do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "organizations" do
    field :name, :string
    field :slug, :string
    field :active, :boolean, default: true

    has_many :users, LeadFlow.Accounts.User
    has_many :teams, LeadFlow.Accounts.Team

    timestamps(type: :utc_datetime)
  end

  def changeset(organization, attrs) do
    organization
    |> cast(attrs, [:name, :slug, :active])
    |> validate_required([:name, :slug])
    |> update_change(:slug, &slugify/1)
    |> unique_constraint(:slug)
  end

  defp slugify(nil), do: nil

  defp slugify(value) do
    value
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9]+/, "-")
    |> String.trim("-")
  end
end
