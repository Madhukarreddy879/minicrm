defmodule LeadFlow.Leads.LeadNote do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "lead_notes" do
    field :body, :string

    belongs_to :organization, LeadFlow.Accounts.Organization
    belongs_to :lead, LeadFlow.Leads.Lead
    belongs_to :author_user, LeadFlow.Accounts.User

    timestamps(type: :utc_datetime)
  end

  def changeset(note, attrs) do
    note
    |> cast(attrs, [:organization_id, :lead_id, :author_user_id, :body])
    |> validate_required([:organization_id, :lead_id, :author_user_id, :body])
    |> validate_length(:body, min: 1, max: 5_000)
  end
end
