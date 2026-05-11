defmodule LeadFlow.Accounts.User do
  use Ecto.Schema
  import Ecto.Changeset

  alias LeadFlow.Accounts.Password

  @roles ~w(owner admin manager telecaller)

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "users" do
    field :name, :string
    field :email, :string
    field :phone, :string
    field :role, :string, default: "telecaller"
    field :password, :string, virtual: true, redact: true
    field :password_hash, :string, redact: true
    field :active, :boolean, default: true
    field :available, :boolean, default: false
    field :last_login_at, :utc_datetime

    belongs_to :organization, LeadFlow.Accounts.Organization
    has_many :team_members, LeadFlow.Accounts.TeamMember
    has_many :teams, through: [:team_members, :team]

    timestamps(type: :utc_datetime)
  end

  def roles, do: @roles

  def create_changeset(user, attrs) do
    user
    |> cast(attrs, [
      :organization_id,
      :name,
      :email,
      :phone,
      :role,
      :active,
      :available,
      :password
    ])
    |> validate_common()
    |> validate_required([:password])
    |> validate_length(:password, min: 8, max: 72)
    |> put_password_hash()
  end

  def update_changeset(user, attrs) do
    user
    |> cast(attrs, [:name, :email, :phone, :role, :active, :available, :password])
    |> validate_common()
    |> validate_length(:password, min: 8, max: 72)
    |> put_password_hash()
  end

  def availability_changeset(user, attrs) do
    user
    |> cast(attrs, [:available])
    |> validate_required([:available])
  end

  defp validate_common(changeset) do
    changeset
    |> validate_required([:organization_id, :name, :email, :role])
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+$/, message: "must have the @ sign and no spaces")
    |> validate_inclusion(:role, @roles)
    |> unique_constraint(:email, name: :users_organization_id_email_index)
  end

  defp put_password_hash(changeset) do
    case get_change(changeset, :password) do
      password when is_binary(password) ->
        put_change(changeset, :password_hash, Password.hash(password))

      _ ->
        changeset
    end
  end
end
