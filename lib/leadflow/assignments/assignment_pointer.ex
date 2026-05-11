defmodule LeadFlow.Assignments.AssignmentPointer do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "assignment_pointers" do
    field :position, :integer, default: -1

    belongs_to :organization, LeadFlow.Accounts.Organization
    belongs_to :assignment_rule, LeadFlow.Assignments.AssignmentRule
    belongs_to :team, LeadFlow.Accounts.Team
    belongs_to :last_assigned_user, LeadFlow.Accounts.User

    timestamps(type: :utc_datetime)
  end

  def changeset(pointer, attrs) do
    pointer
    |> cast(attrs, [
      :organization_id,
      :assignment_rule_id,
      :team_id,
      :last_assigned_user_id,
      :position
    ])
    |> validate_required([:organization_id, :assignment_rule_id, :team_id, :position])
    |> unique_constraint([:organization_id, :assignment_rule_id, :team_id],
      name: :assignment_pointers_organization_id_assignment_rule_id_team_id_index
    )
  end
end
