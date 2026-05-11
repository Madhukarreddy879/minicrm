defmodule LeadFlow.Assignments.AssignmentRule do
  use Ecto.Schema
  import Ecto.Changeset

  alias LeadFlow.Leads.Lead

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "assignment_rules" do
    field :name, :string
    field :description, :string
    field :active, :boolean, default: true
    field :priority, :integer, default: 0
    field :max_active_leads_per_user, :integer
    field :filter_city, :string
    field :filter_priority, :string

    belongs_to :organization, LeadFlow.Accounts.Organization
    belongs_to :team, LeadFlow.Accounts.Team
    belongs_to :filter_pipeline, LeadFlow.Pipelines.Pipeline
    belongs_to :filter_lead_source, LeadFlow.Leads.LeadSource
    belongs_to :filter_campaign, LeadFlow.Leads.Campaign

    has_one :assignment_pointer, LeadFlow.Assignments.AssignmentPointer
    has_many :lead_assignments, LeadFlow.Assignments.LeadAssignment
    has_many :assignment_events, LeadFlow.Assignments.AssignmentEvent

    timestamps(type: :utc_datetime)
  end

  def changeset(rule, attrs) do
    rule
    |> cast(attrs, [
      :organization_id,
      :team_id,
      :name,
      :description,
      :active,
      :priority,
      :max_active_leads_per_user,
      :filter_pipeline_id,
      :filter_lead_source_id,
      :filter_campaign_id,
      :filter_city,
      :filter_priority
    ])
    |> validate_required([:organization_id, :team_id, :name, :priority])
    |> validate_number(:priority, greater_than_or_equal_to: 0)
    |> validate_number(:max_active_leads_per_user, greater_than: 0)
    |> validate_inclusion(:filter_priority, Lead.priorities())
    |> unique_constraint(:name, name: :assignment_rules_organization_id_name_index)
  end
end
