defmodule LeadFlow.Repo.Migrations.AddPhase3LeadImportsAndAssignment do
  use Ecto.Migration

  def change do
    alter table(:leads) do
      add :assigned_team_id, references(:teams, type: :binary_id, on_delete: :nilify_all)
    end

    create index(:leads, [:organization_id, :assigned_team_id])

    create table(:lead_imports, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :organization_id, references(:organizations, type: :binary_id, on_delete: :delete_all),
        null: false

      add :created_by_user_id, references(:users, type: :binary_id, on_delete: :nilify_all),
        null: false

      add :filename, :string, null: false
      add :status, :string, null: false, default: "previewed"
      add :column_mapping, :map, null: false, default: %{}
      add :preview_rows, :map, null: false, default: %{}
      add :errors, :map, null: false, default: %{}
      add :total_rows, :integer, null: false, default: 0
      add :valid_rows, :integer, null: false, default: 0
      add :duplicate_rows, :integer, null: false, default: 0
      add :invalid_rows, :integer, null: false, default: 0
      add :imported_rows, :integer, null: false, default: 0

      timestamps(type: :utc_datetime)
    end

    create index(:lead_imports, [:organization_id, :inserted_at])
    create index(:lead_imports, [:organization_id, :status])
  end
end
