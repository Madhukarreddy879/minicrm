defmodule LeadFlow.Accounts do
  @moduledoc "Accounts, tenancy users, teams, auth tokens, and audit helpers."

  import Ecto.Query

  alias LeadFlow.Accounts.{Organization, Password, Team, TeamMember, User, UserToken}
  alias LeadFlow.Audit.AuditLog
  alias LeadFlow.Pipelines
  alias LeadFlow.Repo

  def list_organizations, do: Repo.all(from o in Organization, order_by: o.name)

  def get_organization!(id), do: Repo.get!(Organization, id)

  def create_organization(attrs) do
    %Organization{}
    |> Organization.changeset(attrs)
    |> Repo.insert()
  end

  def list_users(organization_id) do
    User
    |> where([u], u.organization_id == ^organization_id)
    |> order_by([u], asc: u.name)
    |> Repo.all()
  end

  def list_telecallers(organization_id) do
    User
    |> where([u], u.organization_id == ^organization_id and u.role == "telecaller")
    |> order_by([u], asc: u.name)
    |> Repo.all()
  end

  def get_user!(organization_id, id) do
    Repo.get_by!(User, id: id, organization_id: organization_id)
  end

  def get_user_by_email(email) when is_binary(email) do
    Repo.one(
      from u in User,
        where: fragment("lower(?)", u.email) == ^String.downcase(email),
        preload: [:organization]
    )
  end

  def create_user(organization_id, attrs, actor \\ nil) do
    attrs = Map.put(attrs, "organization_id", organization_id)

    Repo.transaction(fn ->
      case %User{} |> User.create_changeset(attrs) |> Repo.insert() do
        {:ok, user} ->
          audit!(organization_id, actor, "user.created", "user", user.id, %{
            "email" => user.email,
            "role" => user.role
          })

          Pipelines.ensure_default_pipeline(organization_id)
          user

        {:error, changeset} ->
          Repo.rollback(changeset)
      end
    end)
    |> unwrap_transaction()
  end

  def update_user(%User{} = user, attrs, actor \\ nil) do
    Repo.transaction(fn ->
      case user |> User.update_changeset(attrs) |> Repo.update() do
        {:ok, user} ->
          audit!(user.organization_id, actor, "user.updated", "user", user.id, %{
            "email" => user.email,
            "role" => user.role
          })

          user

        {:error, changeset} ->
          Repo.rollback(changeset)
      end
    end)
    |> unwrap_transaction()
  end

  def change_user(%User{} = user, attrs \\ %{}), do: User.update_changeset(user, attrs)
  def change_new_user(attrs \\ %{}), do: User.create_changeset(%User{}, attrs)

  def authenticate_user(email, password) do
    with %User{} = user <- get_user_by_email(email),
         true <- Password.verify(password, user.password_hash),
         true <- user.active,
         true <- user.organization.active do
      Repo.update_all(from(u in User, where: u.id == ^user.id),
        set: [last_login_at: DateTime.utc_now(:second)]
      )

      {:ok, user}
    else
      _ -> :error
    end
  end

  def generate_user_session_token(user) do
    {token, user_token} = UserToken.build_session_token(user)
    Repo.insert!(user_token)
    token
  end

  def generate_api_token(user) do
    {token, user_token} = UserToken.build_api_token(user)
    Repo.insert!(user_token)
    token
  end

  def get_user_by_session_token(token) do
    case UserToken.verify_session_token_query(token) do
      nil -> nil
      query -> token |> then(fn _ -> Repo.one(query) end) |> loaded_token_user()
    end
  end

  def get_user_by_api_token(token) do
    case UserToken.verify_api_token_query(token) do
      nil -> nil
      query -> query |> Repo.one() |> loaded_token_user()
    end
  end

  def delete_session_token(token) do
    with {:ok, decoded} <- Base.url_decode64(token, padding: false) do
      Repo.delete_all(UserToken.token_and_context_query(decoded, "session"))
    else
      _ -> {0, nil}
    end
  end

  def delete_api_token(token) do
    with {:ok, decoded} <- Base.url_decode64(token, padding: false) do
      Repo.delete_all(UserToken.token_and_context_query(decoded, "api"))
    else
      _ -> {0, nil}
    end
  end

  def update_availability(%User{} = user, attrs) do
    user
    |> User.availability_changeset(attrs)
    |> Repo.update()
  end

  def list_teams(organization_id) do
    Team
    |> where([t], t.organization_id == ^organization_id)
    |> preload(team_members: [:user])
    |> order_by([t], asc: t.name)
    |> Repo.all()
  end

  def get_team!(organization_id, id) do
    Team
    |> where([t], t.organization_id == ^organization_id and t.id == ^id)
    |> preload(team_members: [:user])
    |> Repo.one!()
  end

  def create_team(organization_id, attrs, actor \\ nil) do
    attrs = Map.put(attrs, "organization_id", organization_id)

    Repo.transaction(fn ->
      case %Team{} |> Team.changeset(attrs) |> Repo.insert() do
        {:ok, team} ->
          audit!(organization_id, actor, "team.created", "team", team.id, %{"name" => team.name})
          team

        {:error, changeset} ->
          Repo.rollback(changeset)
      end
    end)
    |> unwrap_transaction()
  end

  def update_team(%Team{} = team, attrs, actor \\ nil) do
    Repo.transaction(fn ->
      case team |> Team.changeset(attrs) |> Repo.update() do
        {:ok, team} ->
          audit!(team.organization_id, actor, "team.updated", "team", team.id, %{
            "name" => team.name
          })

          team

        {:error, changeset} ->
          Repo.rollback(changeset)
      end
    end)
    |> unwrap_transaction()
  end

  def change_team(%Team{} = team, attrs \\ %{}), do: Team.changeset(team, attrs)
  def change_new_team(attrs \\ %{}), do: Team.changeset(%Team{}, attrs)

  def replace_team_members(%Team{} = team, user_ids, actor \\ nil) when is_list(user_ids) do
    valid_user_ids =
      User
      |> where([u], u.organization_id == ^team.organization_id and u.id in ^user_ids)
      |> select([u], u.id)
      |> Repo.all()

    Repo.transaction(fn ->
      Repo.delete_all(
        from tm in TeamMember,
          where: tm.organization_id == ^team.organization_id and tm.team_id == ^team.id
      )

      Enum.each(valid_user_ids, fn user_id ->
        %TeamMember{}
        |> TeamMember.changeset(%{
          organization_id: team.organization_id,
          team_id: team.id,
          user_id: user_id
        })
        |> Repo.insert!()
      end)

      audit!(team.organization_id, actor, "team.members_replaced", "team", team.id, %{
        "user_ids" => valid_user_ids
      })

      get_team!(team.organization_id, team.id)
    end)
    |> unwrap_transaction()
  end

  def audit!(organization_id, actor, action, entity_type, entity_id, metadata \\ %{}) do
    actor_user_id = if actor, do: actor.id

    %AuditLog{}
    |> AuditLog.changeset(%{
      organization_id: organization_id,
      actor_user_id: actor_user_id,
      action: action,
      entity_type: entity_type,
      entity_id: entity_id,
      metadata: metadata
    })
    |> Repo.insert!()
  end

  defp loaded_token_user(nil), do: nil
  defp loaded_token_user(%UserToken{user: user}), do: user

  defp unwrap_transaction({:ok, value}), do: {:ok, value}
  defp unwrap_transaction({:error, value}), do: {:error, value}
end
