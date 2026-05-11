defmodule LeadFlow.Accounts.TeamMember do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "team_members" do
    belongs_to :organization, LeadFlow.Accounts.Organization
    belongs_to :team, LeadFlow.Accounts.Team
    belongs_to :user, LeadFlow.Accounts.User

    timestamps(type: :utc_datetime)
  end

  def changeset(member, attrs) do
    member
    |> cast(attrs, [:organization_id, :team_id, :user_id])
    |> validate_required([:organization_id, :team_id, :user_id])
    |> unique_constraint(:user_id, name: :team_members_organization_id_team_id_user_id_index)
  end
end
