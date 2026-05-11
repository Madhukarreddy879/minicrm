defmodule LeadFlow.Repo.Migrations.AddPhase4RoundRobinAssignment do
  use Ecto.Migration

  def change do
    create table(:assignment_rules, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :organization_id, references(:organizations, type: :binary_id, on_delete: :delete_all),
        null: false

      add :team_id, references(:teams, type: :binary_id, on_delete: :restrict), null: false
      add :name, :string, null: false
      add :description, :string
      add :active, :boolean, null: false, default: true
      add :priority, :integer, null: false, default: 0
      add :max_active_leads_per_user, :integer

      add :filter_pipeline_id, references(:pipelines, type: :binary_id, on_delete: :nilify_all)

      add :filter_lead_source_id,
          references(:lead_sources, type: :binary_id, on_delete: :nilify_all)

      add :filter_campaign_id, references(:campaigns, type: :binary_id, on_delete: :nilify_all)
      add :filter_city, :string
      add :filter_priority, :string

      timestamps(type: :utc_datetime)
    end

    create unique_index(:assignment_rules, [:organization_id, :name])
    create index(:assignment_rules, [:organization_id, :active, :priority])
    create index(:assignment_rules, [:organization_id, :team_id])
    create index(:assignment_rules, [:organization_id, :filter_pipeline_id])
    create index(:assignment_rules, [:organization_id, :filter_lead_source_id])
    create index(:assignment_rules, [:organization_id, :filter_campaign_id])

    create table(:assignment_pointers, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :organization_id, references(:organizations, type: :binary_id, on_delete: :delete_all),
        null: false

      add :assignment_rule_id,
          references(:assignment_rules, type: :binary_id, on_delete: :delete_all),
          null: false

      add :team_id, references(:teams, type: :binary_id, on_delete: :delete_all), null: false
      add :last_assigned_user_id, references(:users, type: :binary_id, on_delete: :nilify_all)
      add :position, :integer, null: false, default: -1

      timestamps(type: :utc_datetime)
    end

    create unique_index(:assignment_pointers, [:organization_id, :assignment_rule_id, :team_id])

    create table(:lead_assignments, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :organization_id, references(:organizations, type: :binary_id, on_delete: :delete_all),
        null: false

      add :lead_id, references(:leads, type: :binary_id, on_delete: :delete_all), null: false

      add :assignment_rule_id,
          references(:assignment_rules, type: :binary_id, on_delete: :nilify_all)

      add :assigned_team_id, references(:teams, type: :binary_id, on_delete: :nilify_all),
        null: false

      add :assigned_user_id, references(:users, type: :binary_id, on_delete: :nilify_all),
        null: false

      add :status, :string, null: false, default: "active"
      add :assigned_at, :utc_datetime, null: false
      add :released_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create index(:lead_assignments, [:organization_id, :lead_id, :inserted_at])
    create index(:lead_assignments, [:organization_id, :assigned_user_id, :status])

    create unique_index(:lead_assignments, [:organization_id, :lead_id],
             where: "status = 'active'",
             name: :lead_assignments_one_active_per_lead_index
           )

    create table(:assignment_events, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :organization_id, references(:organizations, type: :binary_id, on_delete: :delete_all),
        null: false

      add :lead_id, references(:leads, type: :binary_id, on_delete: :delete_all)

      add :assignment_rule_id,
          references(:assignment_rules, type: :binary_id, on_delete: :nilify_all)

      add :lead_assignment_id,
          references(:lead_assignments, type: :binary_id, on_delete: :nilify_all)

      add :assigned_team_id, references(:teams, type: :binary_id, on_delete: :nilify_all)
      add :assigned_user_id, references(:users, type: :binary_id, on_delete: :nilify_all)
      add :event_type, :string, null: false
      add :reason, :string, null: false
      add :metadata, :map, null: false, default: %{}

      timestamps(updated_at: false, type: :utc_datetime)
    end

    create index(:assignment_events, [:organization_id, :inserted_at])
    create index(:assignment_events, [:organization_id, :lead_id, :inserted_at])
    create index(:assignment_events, [:organization_id, :assignment_rule_id, :inserted_at])
  end
end
