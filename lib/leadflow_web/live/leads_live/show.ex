defmodule LeadFlowWeb.LeadsLive.Show do
  use LeadFlowWeb, :live_view

  alias LeadFlow.Accounts
  alias LeadFlow.Leads
  alias LeadFlow.Pipelines

  on_mount {LeadFlowWeb.UserAuth, :ensure_admin}

  def mount(%{"id" => id}, _session, socket) do
    org_id = socket.assigns.current_user.organization_id
    lead = Leads.get_lead!(org_id, id)
    pipeline = Pipelines.get_pipeline!(org_id, lead.pipeline_id)

    {:ok,
     socket
     |> assign(:lead, lead)
     |> assign(:pipeline, pipeline)
     |> assign(:users, Accounts.list_users(org_id))
     |> assign(:teams, Accounts.list_teams(org_id))
     |> assign(:custom_fields, Leads.list_custom_field_values(lead))
     |> assign(:lead_form, to_form(Leads.change_lead(lead)))
     |> assign(:assignment_form, to_form(assignment_params(lead), as: :assignment))
     |> assign(:note_form, to_form(%{"body" => ""}, as: :note))}
  end

  def handle_event("save_lead", %{"lead" => params}, socket) do
    case Leads.update_lead(socket.assigns.lead, params) do
      {:ok, _lead} ->
        socket = reload_lead(socket)

        {:noreply,
         socket
         |> assign(:lead_form, to_form(Leads.change_lead(socket.assigns.lead)))
         |> put_flash(:info, "Lead updated.")}

      {:error, changeset} ->
        {:noreply, assign(socket, lead_form: to_form(changeset))}
    end
  end

  def handle_event("save_custom_fields", %{"custom_fields" => values}, socket) do
    case Leads.save_custom_field_values(socket.assigns.lead, values) do
      {:ok, _} -> {:noreply, reload_lead(socket) |> put_flash(:info, "Custom fields saved.")}
      {:error, _} -> {:noreply, put_flash(socket, :error, "Could not save custom fields.")}
    end
  end

  def handle_event("add_note", %{"note" => %{"body" => body}}, socket) do
    case Leads.create_note(socket.assigns.lead, socket.assigns.current_user, %{"body" => body}) do
      {:ok, _note} ->
        {:noreply,
         reload_lead(socket)
         |> put_flash(:info, "Note added.")
         |> assign(:note_form, to_form(%{"body" => ""}, as: :note))}

      {:error, changeset} ->
        {:noreply, assign(socket, note_form: to_form(changeset))}
    end
  end

  def handle_event("move_stage", %{"stage-id" => stage_id}, socket) do
    case Leads.move_lead_to_stage(socket.assigns.lead, stage_id, socket.assigns.current_user) do
      {:ok, lead} ->
        {:noreply, assign(socket, lead: lead) |> put_flash(:info, "Lead stage updated.")}

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "Could not update stage.")}
    end
  end

  def handle_event("assign_lead", %{"assignment" => params}, socket) do
    case Leads.assign_lead(socket.assigns.lead, params, socket.assigns.current_user) do
      {:ok, _lead} ->
        socket = reload_lead(socket)

        {:noreply,
         socket
         |> assign(
           :assignment_form,
           to_form(assignment_params(socket.assigns.lead), as: :assignment)
         )
         |> put_flash(:info, "Lead assignment updated.")}

      {:error, changeset} ->
        {:noreply,
         socket
         |> assign(:assignment_form, to_form(params, as: :assignment))
         |> put_flash(:error, assignment_error(changeset))}
    end
  end

  defp reload_lead(socket) do
    lead = Leads.get_lead!(socket.assigns.current_user.organization_id, socket.assigns.lead.id)

    socket
    |> assign(:lead, lead)
    |> assign(:custom_fields, Leads.list_custom_field_values(lead))
  end

  defp assignment_params(lead) do
    %{
      "assigned_user_id" => lead.assigned_user_id || "",
      "assigned_team_id" => lead.assigned_team_id || ""
    }
  end

  defp assignment_error(changeset) do
    changeset.errors
    |> Keyword.values()
    |> List.first()
    |> case do
      {message, _opts} -> message
      _ -> "Could not update assignment."
    end
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={%{user: @current_user}}>
      <div class="space-y-8">
        <div class="flex flex-col justify-between gap-4 sm:flex-row sm:items-start">
          <div>
            <.link
              navigate={~p"/leads"}
              class="text-sm font-bold text-emerald-700 hover:text-emerald-900"
            >
              ← Back to leads
            </.link>
            <div class="mt-4 flex flex-wrap items-center gap-3">
              <h1 class="text-3xl font-bold tracking-tight text-slate-950">{@lead.name}</h1>
              <span class="rounded-full bg-emerald-50 px-3 py-1 text-xs font-bold text-emerald-700">
                {@lead.pipeline_stage.name}
              </span>
              <span class="rounded-full bg-slate-100 px-3 py-1 text-xs font-bold capitalize text-slate-700">
                {@lead.priority}
              </span>
            </div>
            <p class="mt-2 text-sm text-slate-500">
              {@lead.company || "No company"} · {@lead.city || "No city"}
            </p>
          </div>
          <div class="rounded-2xl border border-slate-200 bg-white p-4 text-sm shadow-sm">
            <p class="font-bold text-slate-950">Current stage</p>
            <p class="mt-1 text-slate-500">{@lead.pipeline_stage.category}</p>
          </div>
        </div>

        <div class="grid gap-6 xl:grid-cols-[1fr_420px]">
          <section class="space-y-6">
            <div class="rounded-2xl border border-slate-200 bg-white p-6 shadow-sm">
              <h2 class="text-lg font-bold text-slate-950">Contact details</h2>
              <dl class="mt-5 grid gap-4 sm:grid-cols-2">
                <div>
                  <dt class="text-xs font-bold uppercase tracking-wide text-slate-400">Phone</dt>
                  <dd class="mt-1 text-sm font-semibold text-slate-900">{@lead.phone || "—"}</dd>
                </div>
                <div>
                  <dt class="text-xs font-bold uppercase tracking-wide text-slate-400">Email</dt>
                  <dd class="mt-1 text-sm font-semibold text-slate-900">{@lead.email || "—"}</dd>
                </div>
                <div>
                  <dt class="text-xs font-bold uppercase tracking-wide text-slate-400">Source</dt>
                  <dd class="mt-1 text-sm font-semibold text-slate-900">
                    {if @lead.lead_source, do: @lead.lead_source.name, else: "Manual"}
                  </dd>
                </div>
                <div>
                  <dt class="text-xs font-bold uppercase tracking-wide text-slate-400">
                    Assigned to
                  </dt>
                  <dd class="mt-1 text-sm font-semibold text-slate-900">
                    {if @lead.assigned_user, do: @lead.assigned_user.name, else: "Unassigned"}
                  </dd>
                </div>
                <div>
                  <dt class="text-xs font-bold uppercase tracking-wide text-slate-400">Team</dt>
                  <dd class="mt-1 text-sm font-semibold text-slate-900">
                    {if @lead.assigned_team, do: @lead.assigned_team.name, else: "No team"}
                  </dd>
                </div>
              </dl>
            </div>

            <div class="rounded-2xl border border-slate-200 bg-white p-6 shadow-sm">
              <h2 class="text-lg font-bold text-slate-950">Pipeline stage</h2>
              <div id="stage-actions" class="mt-5 flex flex-wrap gap-2">
                <button
                  :for={stage <- @pipeline.stages}
                  id={"stage-action-#{stage.id}"}
                  phx-click="move_stage"
                  phx-value-stage-id={stage.id}
                  class={[
                    "rounded-full px-3 py-2 text-xs font-bold transition",
                    if(stage.id == @lead.pipeline_stage_id,
                      do: "bg-slate-950 text-white",
                      else: "bg-slate-100 text-slate-700 hover:bg-emerald-50 hover:text-emerald-700"
                    )
                  ]}
                >
                  {stage.position + 1}. {stage.name}
                </button>
              </div>
            </div>

            <div class="rounded-2xl border border-slate-200 bg-white p-6 shadow-sm">
              <h2 class="text-lg font-bold text-slate-950">Timeline</h2>
              <div id="lead-timeline" class="mt-5 space-y-4">
                <div
                  :for={change <- @lead.stage_changes}
                  id={"stage-change-#{change.id}"}
                  class="rounded-xl border border-slate-100 bg-slate-50 p-4"
                >
                  <p class="text-sm font-semibold text-slate-900">Moved to {change.to_stage.name}</p>
                  <p class="mt-1 text-xs text-slate-500">
                    {Calendar.strftime(change.inserted_at, "%d %b %Y, %H:%M")}
                  </p>
                </div>
                <div
                  :for={note <- @lead.notes}
                  id={"note-#{note.id}"}
                  class="rounded-xl border border-emerald-100 bg-emerald-50/60 p-4"
                >
                  <p class="text-sm text-slate-900">{note.body}</p>
                  <p class="mt-2 text-xs font-semibold text-emerald-700">
                    {note.author_user.name} · {Calendar.strftime(note.inserted_at, "%d %b %Y, %H:%M")}
                  </p>
                </div>
              </div>
            </div>
          </section>

          <aside class="space-y-6">
            <div class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
              <h2 class="text-lg font-bold text-slate-950">Assignment</h2>
              <.form
                for={@assignment_form}
                id="lead-assignment-form"
                phx-submit="assign_lead"
                class="mt-5 space-y-4"
              >
                <.input
                  field={@assignment_form[:assigned_team_id]}
                  type="select"
                  label="Team"
                  options={[{"No team", ""} | Enum.map(@teams, &{&1.name, &1.id})]}
                />
                <.input
                  field={@assignment_form[:assigned_user_id]}
                  type="select"
                  label="User"
                  options={[{"Unassigned", ""} | Enum.map(@users, &{&1.name, &1.id})]}
                />
                <button
                  id="save-assignment"
                  class="w-full rounded-xl bg-emerald-600 px-4 py-3 text-sm font-bold text-white transition hover:bg-emerald-700"
                  type="submit"
                >
                  Save assignment
                </button>
              </.form>
            </div>

            <div class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
              <h2 class="text-lg font-bold text-slate-950">Edit lead</h2>
              <.form
                for={@lead_form}
                id="lead-edit-form"
                phx-submit="save_lead"
                class="mt-5 space-y-4"
              >
                <.input field={@lead_form[:name]} label="Name" />
                <.input field={@lead_form[:phone]} label="Phone" />
                <.input field={@lead_form[:email]} type="email" label="Email" />
                <.input field={@lead_form[:company]} label="Company" />
                <.input field={@lead_form[:city]} label="City" />
                <.input
                  field={@lead_form[:priority]}
                  type="select"
                  label="Priority"
                  options={LeadFlow.Leads.Lead.priorities()}
                />
                <button
                  id="update-lead"
                  class="w-full rounded-xl bg-slate-950 px-4 py-3 text-sm font-bold text-white transition hover:bg-emerald-700"
                  type="submit"
                >
                  Update lead
                </button>
              </.form>
            </div>

            <div class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
              <h2 class="text-lg font-bold text-slate-950">Custom fields</h2>
              <.form
                :if={@custom_fields != []}
                for={to_form(%{}, as: :custom_fields)}
                id="lead-custom-fields-form"
                phx-submit="save_custom_fields"
                class="mt-5 space-y-4"
              >
                <div :for={{definition, value} <- @custom_fields}>
                  <.input
                    id={"custom-field-#{definition.id}"}
                    name={"custom_fields[#{definition.id}]"}
                    value={value}
                    label={definition.name}
                  />
                </div>
                <button
                  id="save-custom-fields"
                  class="w-full rounded-xl bg-emerald-600 px-4 py-3 text-sm font-bold text-white"
                  type="submit"
                >
                  Save custom fields
                </button>
              </.form>
              <p :if={@custom_fields == []} class="mt-3 text-sm text-slate-500">
                No custom fields configured.
              </p>
            </div>

            <div class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
              <h2 class="text-lg font-bold text-slate-950">Add note</h2>
              <.form for={@note_form} id="lead-note-form" phx-submit="add_note" class="mt-5 space-y-4">
                <.input field={@note_form[:body]} type="textarea" label="Note" />
                <button
                  id="save-note"
                  class="w-full rounded-xl bg-emerald-600 px-4 py-3 text-sm font-bold text-white transition hover:bg-emerald-700"
                  type="submit"
                >
                  Save note
                </button>
              </.form>
            </div>
          </aside>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
