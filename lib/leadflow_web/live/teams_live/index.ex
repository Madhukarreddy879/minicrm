defmodule LeadFlowWeb.TeamsLive.Index do
  use LeadFlowWeb, :live_view

  alias LeadFlow.Accounts
  alias LeadFlow.Accounts.Team

  on_mount {LeadFlowWeb.UserAuth, :ensure_admin}

  def mount(_params, _session, socket) do
    org_id = socket.assigns.current_user.organization_id

    {:ok,
     socket
     |> assign(:teams, Accounts.list_teams(org_id))
     |> assign(:users, Accounts.list_users(org_id))
     |> assign(:editing_team, nil)
     |> assign(:selected_user_ids, [])
     |> assign(:form, to_form(Accounts.change_new_team(%{"organization_id" => org_id})))}
  end

  def handle_event("new", _params, socket) do
    org_id = socket.assigns.current_user.organization_id

    {:noreply,
     socket
     |> assign(:editing_team, nil)
     |> assign(:selected_user_ids, [])
     |> assign(:form, to_form(Accounts.change_new_team(%{"organization_id" => org_id})))}
  end

  def handle_event("edit", %{"id" => id}, socket) do
    team = Accounts.get_team!(socket.assigns.current_user.organization_id, id)
    selected = Enum.map(team.team_members, & &1.user_id)

    {:noreply,
     socket
     |> assign(:editing_team, team)
     |> assign(:selected_user_ids, selected)
     |> assign(:form, to_form(Accounts.change_team(team)))}
  end

  def handle_event("save", %{"team" => params} = all_params, socket) do
    org_id = socket.assigns.current_user.organization_id
    actor = socket.assigns.current_user
    user_ids = Map.get(all_params, "member_ids", [])

    result =
      case socket.assigns.editing_team do
        %Team{} = team -> Accounts.update_team(team, params, actor)
        nil -> Accounts.create_team(org_id, params, actor)
      end

    case result do
      {:ok, team} ->
        {:ok, _team} = Accounts.replace_team_members(team, user_ids, actor)

        {:noreply,
         socket
         |> put_flash(:info, "Team saved.")
         |> assign(:teams, Accounts.list_teams(org_id))
         |> assign(:editing_team, nil)
         |> assign(:selected_user_ids, [])
         |> assign(:form, to_form(Accounts.change_new_team(%{"organization_id" => org_id})))}

      {:error, changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={%{user: @current_user}}>
      <div class="space-y-8">
        <div class="flex flex-col justify-between gap-4 sm:flex-row sm:items-end">
          <div>
            <p class="text-sm font-bold uppercase tracking-[0.18em] text-emerald-600">Sales floor</p>
            <h1 class="mt-2 text-3xl font-bold tracking-tight text-slate-950">Teams</h1>
            <p class="mt-2 text-sm text-slate-500">
              Build teams for assignment rules and manager reporting.
            </p>
          </div>
          <button
            id="new-team"
            phx-click="new"
            class="rounded-xl bg-slate-950 px-4 py-2.5 text-sm font-bold text-white transition hover:-translate-y-0.5 hover:bg-emerald-600"
          >
            New team
          </button>
        </div>

        <div class="grid gap-6 xl:grid-cols-[1fr_420px]">
          <section id="teams-list" class="grid gap-4">
            <div
              :if={@teams == []}
              class="rounded-2xl border border-dashed border-slate-300 bg-white p-10 text-center text-slate-500"
            >
              No teams yet. Create your first calling team.
            </div>
            <article
              :for={team <- @teams}
              id={"team-#{team.id}"}
              class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm transition hover:-translate-y-0.5 hover:shadow-md"
            >
              <div class="flex items-start justify-between gap-4">
                <div>
                  <h2 class="text-lg font-bold text-slate-950">{team.name}</h2>
                  <p class="mt-1 text-sm text-slate-500">{team.description || "No description"}</p>
                </div>
                <button
                  phx-click="edit"
                  phx-value-id={team.id}
                  class="text-sm font-bold text-emerald-700"
                >
                  Edit
                </button>
              </div>
              <div class="mt-4 flex flex-wrap gap-2">
                <span
                  :for={member <- team.team_members}
                  class="rounded-full bg-slate-100 px-3 py-1 text-xs font-bold text-slate-700"
                >
                  {member.user.name}
                </span>
                <span
                  :if={team.team_members == []}
                  class="rounded-full bg-amber-50 px-3 py-1 text-xs font-bold text-amber-700"
                >
                  No members
                </span>
              </div>
            </article>
          </section>

          <section class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <h2 class="text-lg font-bold text-slate-950">
              {if @editing_team, do: "Edit team", else: "Create team"}
            </h2>
            <.form for={@form} id="team-form" phx-submit="save" class="mt-5 space-y-4">
              <.input field={@form[:name]} label="Name" />
              <.input field={@form[:description]} label="Description" />
              <.input field={@form[:active]} type="checkbox" label="Active" />
              <div>
                <p class="mb-2 text-sm font-semibold text-slate-700">Members</p>
                <div
                  id="team-members"
                  class="max-h-56 space-y-2 overflow-auto rounded-xl border border-slate-200 p-3"
                >
                  <label
                    :for={user <- @users}
                    class="flex items-center gap-3 rounded-lg px-2 py-2 text-sm hover:bg-slate-50"
                  >
                    <input
                      type="checkbox"
                      name="member_ids[]"
                      value={user.id}
                      checked={user.id in @selected_user_ids}
                      class="rounded border-slate-300 text-emerald-600"
                    />
                    <span>{user.name}</span><span class="text-xs text-slate-400">{user.role}</span>
                  </label>
                </div>
              </div>
              <button
                id="save-team"
                class="w-full rounded-xl bg-emerald-600 px-4 py-3 text-sm font-bold text-white transition hover:bg-emerald-700"
                type="submit"
              >
                Save team
              </button>
            </.form>
          </section>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
