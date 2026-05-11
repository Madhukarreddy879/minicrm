defmodule LeadFlow.Accounts.Team do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "teams" do
    field :name, :string
    field :description, :string
    field :active, :boolean, default: true

    belongs_to :organization, LeadFlow.Accounts.Organization
    has_many :team_members, LeadFlow.Accounts.TeamMember
    has_many :users, through: [:team_members, :user]

    timestamps(type: :utc_datetime)
  end

  def changeset(team, attrs) do
    team
    |> cast(attrs, [:organization_id, :name, :description, :active])
    |> validate_required([:organization_id, :name])
    |> unique_constraint(:name, name: :teams_organization_id_name_index)
  end
end
