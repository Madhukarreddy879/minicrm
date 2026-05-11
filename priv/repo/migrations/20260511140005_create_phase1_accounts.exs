defmodule LeadFlow.Repo.Migrations.CreatePhase1Accounts do
  use Ecto.Migration

  def change do
    execute "CREATE EXTENSION IF NOT EXISTS citext", "DROP EXTENSION IF EXISTS citext"

    create table(:organizations, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :name, :string, null: false
      add :slug, :string, null: false
      add :active, :boolean, null: false, default: true

      timestamps(type: :utc_datetime)
    end

    create unique_index(:organizations, [:slug])

    create table(:users, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :organization_id, references(:organizations, type: :binary_id, on_delete: :delete_all),
        null: false

      add :name, :string, null: false
      add :email, :citext, null: false
      add :phone, :string
      add :role, :string, null: false, default: "telecaller"
      add :password_hash, :string, null: false
      add :active, :boolean, null: false, default: true
      add :available, :boolean, null: false, default: false
      add :last_login_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create unique_index(:users, [:organization_id, :email])
    create index(:users, [:organization_id, :role])
    create index(:users, [:organization_id, :active])

    create table(:user_tokens, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :user_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false

      add :organization_id, references(:organizations, type: :binary_id, on_delete: :delete_all),
        null: false

      add :token, :binary, null: false
      add :context, :string, null: false
      add :sent_to, :string
      add :last_used_at, :utc_datetime

      timestamps(updated_at: false, type: :utc_datetime)
    end

    create unique_index(:user_tokens, [:context, :token])
    create index(:user_tokens, [:user_id])
    create index(:user_tokens, [:organization_id])

    create table(:teams, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :organization_id, references(:organizations, type: :binary_id, on_delete: :delete_all),
        null: false

      add :name, :string, null: false
      add :description, :string
      add :active, :boolean, null: false, default: true

      timestamps(type: :utc_datetime)
    end

    create unique_index(:teams, [:organization_id, :name])
    create index(:teams, [:organization_id, :active])

    create table(:team_members, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :organization_id, references(:organizations, type: :binary_id, on_delete: :delete_all),
        null: false

      add :team_id, references(:teams, type: :binary_id, on_delete: :delete_all), null: false
      add :user_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:team_members, [:organization_id, :team_id, :user_id])
    create index(:team_members, [:organization_id, :user_id])

    create table(:audit_logs, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :organization_id, references(:organizations, type: :binary_id, on_delete: :delete_all),
        null: false

      add :actor_user_id, references(:users, type: :binary_id, on_delete: :nilify_all)
      add :action, :string, null: false
      add :entity_type, :string, null: false
      add :entity_id, :binary_id
      add :metadata, :map, null: false, default: %{}

      timestamps(updated_at: false, type: :utc_datetime)
    end

    create index(:audit_logs, [:organization_id, :inserted_at])
    create index(:audit_logs, [:organization_id, :entity_type, :entity_id])
  end
end
