defmodule LeadFlow.Leads.LeadImport do
  use Ecto.Schema
  import Ecto.Changeset

  @statuses ~w(previewed imported failed)

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "lead_imports" do
    field :filename, :string
    field :status, :string, default: "previewed"
    field :column_mapping, :map, default: %{}
    field :preview_rows, :map, default: %{}
    field :errors, :map, default: %{}
    field :total_rows, :integer, default: 0
    field :valid_rows, :integer, default: 0
    field :duplicate_rows, :integer, default: 0
    field :invalid_rows, :integer, default: 0
    field :imported_rows, :integer, default: 0

    belongs_to :organization, LeadFlow.Accounts.Organization
    belongs_to :created_by_user, LeadFlow.Accounts.User

    timestamps(type: :utc_datetime)
  end

  def statuses, do: @statuses

  def changeset(import, attrs) do
    import
    |> cast(attrs, [
      :organization_id,
      :created_by_user_id,
      :filename,
      :status,
      :column_mapping,
      :preview_rows,
      :errors,
      :total_rows,
      :valid_rows,
      :duplicate_rows,
      :invalid_rows,
      :imported_rows
    ])
    |> validate_required([:organization_id, :created_by_user_id, :filename, :status])
    |> validate_inclusion(:status, @statuses)
  end
end
