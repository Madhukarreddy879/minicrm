defmodule LeadFlow.Pipelines.PipelineStage do
  use Ecto.Schema
  import Ecto.Changeset

  @categories ~w(new active follow_up won lost)

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "pipeline_stages" do
    field :name, :string
    field :category, :string
    field :position, :integer
    field :color, :string
    field :active, :boolean, default: true

    belongs_to :organization, LeadFlow.Accounts.Organization
    belongs_to :pipeline, LeadFlow.Pipelines.Pipeline

    timestamps(type: :utc_datetime)
  end

  def categories, do: @categories

  def changeset(stage, attrs) do
    stage
    |> cast(attrs, [:organization_id, :pipeline_id, :name, :category, :position, :color, :active])
    |> validate_required([:organization_id, :pipeline_id, :name, :category, :position])
    |> validate_inclusion(:category, @categories)
    |> validate_number(:position, greater_than_or_equal_to: 0)
    |> unique_constraint(:name, name: :pipeline_stages_organization_id_pipeline_id_name_index)
    |> unique_constraint(:position,
      name: :pipeline_stages_organization_id_pipeline_id_position_index
    )
  end
end
