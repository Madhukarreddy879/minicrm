defmodule LeadFlow.Assignments.LeadAssignment do
  use Ecto.Schema
  import Ecto.Changeset

  @statuses ~w(active released reassigned)

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "lead_assignments" do
    field :status, :string, default: "active"
    field :assigned_at, :utc_datetime
    field :released_at, :utc_datetime

    belongs_to :organization, LeadFlow.Accounts.Organization
    belongs_to :lead, LeadFlow.Leads.Lead
    belongs_to :assignment_rule, LeadFlow.Assignments.AssignmentRule
    belongs_to :assigned_team, LeadFlow.Accounts.Team
    belongs_to :assigned_user, LeadFlow.Accounts.User

    timestamps(type: :utc_datetime)
  end

  def statuses, do: @statuses

  def changeset(assignment, attrs) do
    assignment
    |> cast(attrs, [
      :organization_id,
      :lead_id,
      :assignment_rule_id,
      :assigned_team_id,
      :assigned_user_id,
      :status,
      :assigned_at,
      :released_at
    ])
    |> validate_required([
      :organization_id,
      :lead_id,
      :assigned_team_id,
      :assigned_user_id,
      :status,
      :assigned_at
    ])
    |> validate_inclusion(:status, @statuses)
    |> unique_constraint([:organization_id, :lead_id],
      name: :lead_assignments_one_active_per_lead_index
    )
  end
end
