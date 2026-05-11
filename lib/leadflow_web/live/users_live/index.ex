defmodule LeadFlowWeb.UsersLive.Index do
  use LeadFlowWeb, :live_view

  alias LeadFlow.Accounts
  alias LeadFlow.Accounts.User

  on_mount {LeadFlowWeb.UserAuth, :ensure_admin}

  def mount(_params, _session, socket) do
    org_id = socket.assigns.current_user.organization_id
    users = Accounts.list_users(org_id)

    {:ok,
     socket
     |> assign(:page_title, "Users")
     |> assign(:users, users)
     |> assign(:editing_user, nil)
     |> assign(:form, to_form(Accounts.change_new_user(%{"organization_id" => org_id})))}
  end

  def handle_event("new", _params, socket) do
    org_id = socket.assigns.current_user.organization_id

    {:noreply,
     assign(socket,
       editing_user: nil,
       form: to_form(Accounts.change_new_user(%{"organization_id" => org_id}))
     )}
  end

  def handle_event("edit", %{"id" => id}, socket) do
    user = Accounts.get_user!(socket.assigns.current_user.organization_id, id)
    {:noreply, assign(socket, editing_user: user, form: to_form(Accounts.change_user(user)))}
  end

  def handle_event("save", %{"user" => params}, socket) do
    org_id = socket.assigns.current_user.organization_id
    actor = socket.assigns.current_user

    result =
      case socket.assigns.editing_user do
        %User{} = user -> Accounts.update_user(user, params, actor)
        nil -> Accounts.create_user(org_id, params, actor)
      end

    case result do
      {:ok, _user} ->
        {:noreply,
         socket
         |> put_flash(:info, "User saved.")
         |> assign(:users, Accounts.list_users(org_id))
         |> assign(:editing_user, nil)
         |> assign(:form, to_form(Accounts.change_new_user(%{"organization_id" => org_id})))}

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
            <p class="text-sm font-bold uppercase tracking-[0.18em] text-emerald-600">
              Tenant access
            </p>
            <h1 class="mt-2 text-3xl font-bold tracking-tight text-slate-950">Users</h1>
            <p class="mt-2 text-sm text-slate-500">
              Manage admins, managers, and telecallers inside this organization.
            </p>
          </div>
          <button
            id="new-user"
            phx-click="new"
            class="rounded-xl bg-slate-950 px-4 py-2.5 text-sm font-bold text-white transition hover:-translate-y-0.5 hover:bg-emerald-600"
          >
            New user
          </button>
        </div>

        <div class="grid gap-6 xl:grid-cols-[1fr_420px]">
          <section
            id="users-table"
            class="overflow-hidden rounded-2xl border border-slate-200 bg-white shadow-sm"
          >
            <table class="w-full text-left text-sm">
              <thead class="bg-slate-50 text-xs uppercase tracking-wide text-slate-500">
                <tr>
                  <th class="px-5 py-4">User</th>
                  <th class="px-5 py-4">Role</th>
                  <th class="px-5 py-4">Status</th>
                  <th class="px-5 py-4"></th>
                </tr>
              </thead>
              <tbody class="divide-y divide-slate-100">
                <tr :for={user <- @users} id={"user-#{user.id}"} class="hover:bg-slate-50/70">
                  <td class="px-5 py-4">
                    <div class="font-semibold text-slate-900">{user.name}</div>
                    <div class="text-xs text-slate-500">{user.email}</div>
                  </td>
                  <td class="px-5 py-4">
                    <span class="rounded-full bg-slate-100 px-2.5 py-1 text-xs font-bold capitalize text-slate-700">
                      {user.role}
                    </span>
                  </td>
                  <td class="px-5 py-4">
                    <span class={[
                      "rounded-full px-2.5 py-1 text-xs font-bold",
                      if(user.active,
                        do: "bg-emerald-50 text-emerald-700",
                        else: "bg-rose-50 text-rose-700"
                      )
                    ]}>
                      {if(user.active, do: "Active", else: "Inactive")}
                    </span>
                  </td>
                  <td class="px-5 py-4 text-right">
                    <button
                      phx-click="edit"
                      phx-value-id={user.id}
                      class="text-sm font-bold text-emerald-700 hover:text-emerald-900"
                    >
                      Edit
                    </button>
                  </td>
                </tr>
              </tbody>
            </table>
          </section>

          <section class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <h2 class="text-lg font-bold text-slate-950">
              {if @editing_user, do: "Edit user", else: "Create user"}
            </h2>
            <.form for={@form} id="user-form" phx-submit="save" class="mt-5 space-y-4">
              <.input field={@form[:name]} label="Name" />
              <.input field={@form[:email]} type="email" label="Email" />
              <.input field={@form[:phone]} label="Phone" />
              <.input field={@form[:role]} type="select" label="Role" options={User.roles()} />
              <.input
                field={@form[:password]}
                type="password"
                label={if @editing_user, do: "New password (optional)", else: "Password"}
              />
              <.input field={@form[:active]} type="checkbox" label="Active" />
              <.input field={@form[:available]} type="checkbox" label="Available for calls" />
              <button
                id="save-user"
                class="w-full rounded-xl bg-emerald-600 px-4 py-3 text-sm font-bold text-white transition hover:bg-emerald-700"
                type="submit"
              >
                Save user
              </button>
            </.form>
          </section>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
