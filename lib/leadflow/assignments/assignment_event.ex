defmodule LeadFlow.Assignments.AssignmentEvent do
  use Ecto.Schema
  import Ecto.Changeset

  @event_types ~w(assigned skipped failed reassigned released simulated)

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "assignment_events" do
    field :event_type, :string
    field :reason, :string
    field :metadata, :map, default: %{}

    belongs_to :organization, LeadFlow.Accounts.Organization
    belongs_to :lead, LeadFlow.Leads.Lead
    belongs_to :assignment_rule, LeadFlow.Assignments.AssignmentRule
    belongs_to :lead_assignment, LeadFlow.Assignments.LeadAssignment
    belongs_to :assigned_team, LeadFlow.Accounts.Team
    belongs_to :assigned_user, LeadFlow.Accounts.User

    timestamps(updated_at: false, type: :utc_datetime)
  end

  def changeset(event, attrs) do
    event
    |> cast(attrs, [
      :organization_id,
      :lead_id,
      :assignment_rule_id,
      :lead_assignment_id,
      :assigned_team_id,
      :assigned_user_id,
      :event_type,
      :reason,
      :metadata
    ])
    |> validate_required([:organization_id, :event_type, :reason])
    |> validate_inclusion(:event_type, @event_types)
  end
end
