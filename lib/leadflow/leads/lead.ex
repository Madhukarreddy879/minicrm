defmodule LeadFlow.Leads.Lead do
  use Ecto.Schema
  import Ecto.Changeset

  @statuses ~w(open won lost archived)
  @priorities ~w(low normal high urgent)

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "leads" do
    field :name, :string
    field :phone, :string
    field :email, :string
    field :company, :string
    field :city, :string
    field :status, :string, default: "open"
    field :priority, :string, default: "normal"
    field :last_activity_at, :utc_datetime

    belongs_to :organization, LeadFlow.Accounts.Organization
    belongs_to :pipeline, LeadFlow.Pipelines.Pipeline
    belongs_to :pipeline_stage, LeadFlow.Pipelines.PipelineStage
    belongs_to :lead_source, LeadFlow.Leads.LeadSource
    belongs_to :campaign, LeadFlow.Leads.Campaign
    belongs_to :assigned_user, LeadFlow.Accounts.User
    belongs_to :assigned_team, LeadFlow.Accounts.Team
    has_many :notes, LeadFlow.Leads.LeadNote
    has_many :stage_changes, LeadFlow.Leads.LeadStageChange

    timestamps(type: :utc_datetime)
  end

  def statuses, do: @statuses
  def priorities, do: @priorities

  def changeset(lead, attrs) do
    lead
    |> cast(attrs, [
      :organization_id,
      :pipeline_id,
      :pipeline_stage_id,
      :lead_source_id,
      :campaign_id,
      :assigned_user_id,
      :assigned_team_id,
      :name,
      :phone,
      :email,
      :company,
      :city,
      :status,
      :priority,
      :last_activity_at
    ])
    |> validate_required([
      :organization_id,
      :pipeline_id,
      :pipeline_stage_id,
      :name,
      :status,
      :priority
    ])
    |> validate_inclusion(:status, @statuses)
    |> validate_inclusion(:priority, @priorities)
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+$/, message: "must have the @ sign and no spaces")
    |> unique_constraint(:phone, name: :leads_organization_id_phone_index)
    |> unique_constraint(:email, name: :leads_organization_id_email_index)
  end
end
