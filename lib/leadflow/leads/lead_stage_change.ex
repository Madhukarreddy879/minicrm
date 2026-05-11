defmodule LeadFlow.Leads.LeadStageChange do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "lead_stage_changes" do
    belongs_to :organization, LeadFlow.Accounts.Organization
    belongs_to :lead, LeadFlow.Leads.Lead
    belongs_to :from_stage, LeadFlow.Pipelines.PipelineStage
    belongs_to :to_stage, LeadFlow.Pipelines.PipelineStage
    belongs_to :changed_by_user, LeadFlow.Accounts.User

    timestamps(updated_at: false, type: :utc_datetime)
  end

  def changeset(change, attrs) do
    change
    |> cast(attrs, [:organization_id, :lead_id, :from_stage_id, :to_stage_id, :changed_by_user_id])
    |> validate_required([:organization_id, :lead_id, :to_stage_id])
  end
end
