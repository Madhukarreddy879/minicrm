defmodule LeadFlow.Pipelines.Pipeline do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "pipelines" do
    field :name, :string
    field :description, :string
    field :default, :boolean, default: false
    field :active, :boolean, default: true

    belongs_to :organization, LeadFlow.Accounts.Organization
    has_many :stages, LeadFlow.Pipelines.PipelineStage

    timestamps(type: :utc_datetime)
  end

  def changeset(pipeline, attrs) do
    pipeline
    |> cast(attrs, [:organization_id, :name, :description, :default, :active])
    |> validate_required([:organization_id, :name])
    |> unique_constraint(:name, name: :pipelines_organization_id_name_index)
  end
end
