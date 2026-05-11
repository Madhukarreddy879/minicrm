defmodule LeadFlow.Repo.Migrations.CreatePhase2LeadCore do
  use Ecto.Migration

  def change do
    create table(:pipelines, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :organization_id, references(:organizations, type: :binary_id, on_delete: :delete_all),
        null: false

      add :name, :string, null: false
      add :description, :string
      add :default, :boolean, null: false, default: false
      add :active, :boolean, null: false, default: true

      timestamps(type: :utc_datetime)
    end

    create unique_index(:pipelines, [:organization_id, :name])
    create index(:pipelines, [:organization_id, :default])

    create table(:pipeline_stages, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :organization_id, references(:organizations, type: :binary_id, on_delete: :delete_all),
        null: false

      add :pipeline_id, references(:pipelines, type: :binary_id, on_delete: :delete_all),
        null: false

      add :name, :string, null: false
      add :category, :string, null: false
      add :position, :integer, null: false
      add :color, :string
      add :active, :boolean, null: false, default: true

      timestamps(type: :utc_datetime)
    end

    create unique_index(:pipeline_stages, [:organization_id, :pipeline_id, :name])
    create unique_index(:pipeline_stages, [:organization_id, :pipeline_id, :position])
    create index(:pipeline_stages, [:organization_id, :category])

    create table(:lead_sources, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :organization_id, references(:organizations, type: :binary_id, on_delete: :delete_all),
        null: false

      add :name, :string, null: false
      add :kind, :string, null: false, default: "manual"
      add :active, :boolean, null: false, default: true

      timestamps(type: :utc_datetime)
    end

    create unique_index(:lead_sources, [:organization_id, :name])

    create table(:campaigns, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :organization_id, references(:organizations, type: :binary_id, on_delete: :delete_all),
        null: false

      add :lead_source_id, references(:lead_sources, type: :binary_id, on_delete: :nilify_all)
      add :name, :string, null: false
      add :active, :boolean, null: false, default: true

      timestamps(type: :utc_datetime)
    end

    create unique_index(:campaigns, [:organization_id, :name])
    create index(:campaigns, [:organization_id, :lead_source_id])

    create table(:leads, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :organization_id, references(:organizations, type: :binary_id, on_delete: :delete_all),
        null: false

      add :pipeline_id, references(:pipelines, type: :binary_id, on_delete: :restrict),
        null: false

      add :pipeline_stage_id,
          references(:pipeline_stages, type: :binary_id, on_delete: :restrict),
          null: false

      add :lead_source_id, references(:lead_sources, type: :binary_id, on_delete: :nilify_all)
      add :campaign_id, references(:campaigns, type: :binary_id, on_delete: :nilify_all)
      add :assigned_user_id, references(:users, type: :binary_id, on_delete: :nilify_all)
      add :name, :string, null: false
      add :phone, :string
      add :email, :citext
      add :company, :string
      add :city, :string
      add :status, :string, null: false, default: "open"
      add :priority, :string, null: false, default: "normal"
      add :last_activity_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create index(:leads, [:organization_id, :pipeline_stage_id])
    create index(:leads, [:organization_id, :assigned_user_id])
    create index(:leads, [:organization_id, :lead_source_id])
    create index(:leads, [:organization_id, :inserted_at])
    create unique_index(:leads, [:organization_id, :phone], where: "phone IS NOT NULL")
    create unique_index(:leads, [:organization_id, :email], where: "email IS NOT NULL")

    create table(:lead_stage_changes, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :organization_id, references(:organizations, type: :binary_id, on_delete: :delete_all),
        null: false

      add :lead_id, references(:leads, type: :binary_id, on_delete: :delete_all), null: false
      add :from_stage_id, references(:pipeline_stages, type: :binary_id, on_delete: :nilify_all)

      add :to_stage_id, references(:pipeline_stages, type: :binary_id, on_delete: :nilify_all),
        null: false

      add :changed_by_user_id, references(:users, type: :binary_id, on_delete: :nilify_all)

      timestamps(updated_at: false, type: :utc_datetime)
    end

    create index(:lead_stage_changes, [:organization_id, :lead_id, :inserted_at])

    create table(:lead_notes, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :organization_id, references(:organizations, type: :binary_id, on_delete: :delete_all),
        null: false

      add :lead_id, references(:leads, type: :binary_id, on_delete: :delete_all), null: false

      add :author_user_id, references(:users, type: :binary_id, on_delete: :nilify_all),
        null: false

      add :body, :string, null: false

      timestamps(type: :utc_datetime)
    end

    create index(:lead_notes, [:organization_id, :lead_id, :inserted_at])

    create table(:lead_custom_field_definitions, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :organization_id, references(:organizations, type: :binary_id, on_delete: :delete_all),
        null: false

      add :name, :string, null: false
      add :key, :string, null: false
      add :field_type, :string, null: false, default: "text"
      add :required, :boolean, null: false, default: false
      add :active, :boolean, null: false, default: true
      add :position, :integer, null: false, default: 0

      timestamps(type: :utc_datetime)
    end

    create unique_index(:lead_custom_field_definitions, [:organization_id, :key])

    create table(:lead_custom_field_values, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :organization_id, references(:organizations, type: :binary_id, on_delete: :delete_all),
        null: false

      add :lead_id, references(:leads, type: :binary_id, on_delete: :delete_all), null: false

      add :field_definition_id,
          references(:lead_custom_field_definitions, type: :binary_id, on_delete: :delete_all),
          null: false

      add :value, :string

      timestamps(type: :utc_datetime)
    end

    create unique_index(:lead_custom_field_values, [
             :organization_id,
             :lead_id,
             :field_definition_id
           ])
  end
end
