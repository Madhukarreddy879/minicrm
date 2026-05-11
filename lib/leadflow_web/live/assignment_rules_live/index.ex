defmodule LeadFlowWeb.AssignmentRulesLive.Index do
  use LeadFlowWeb, :live_view

  alias LeadFlow.Accounts
  alias LeadFlow.Assignments
  alias LeadFlow.Assignments.AssignmentRule
  alias LeadFlow.Leads
  alias LeadFlow.Pipelines

  on_mount {LeadFlowWeb.UserAuth, :ensure_admin}

  def mount(_params, _session, socket) do
    org_id = socket.assigns.current_user.organization_id
    Pipelines.ensure_default_pipeline(org_id)

    rules = Assignments.list_rules(org_id)
    events = Assignments.list_events(org_id)

    {:ok,
     socket
     |> assign_reference_data(org_id)
     |> assign_counts(rules, events)
     |> assign(:editing_rule, nil)
     |> assign(:selected_lead_id, nil)
     |> assign(:simulation, nil)
     |> assign(:form, to_form(Assignments.change_new_rule(%{"organization_id" => org_id})))
     |> stream(:rules, rules)
     |> stream(:events, events)}
  end

  def handle_event("new", _params, socket) do
    org_id = socket.assigns.current_user.organization_id

    {:noreply,
     socket
     |> assign(:editing_rule, nil)
     |> assign(:form, to_form(Assignments.change_new_rule(%{"organization_id" => org_id})))}
  end

  def handle_event("edit", %{"id" => id}, socket) do
    rule = Assignments.get_rule!(socket.assigns.current_user.organization_id, id)

    {:noreply,
     socket
     |> assign(:editing_rule, rule)
     |> assign(:form, to_form(Assignments.change_rule(rule)))}
  end

  def handle_event("save", %{"assignment_rule" => params}, socket) do
    org_id = socket.assigns.current_user.organization_id

    result =
      case socket.assigns.editing_rule do
        %AssignmentRule{} = rule -> Assignments.update_rule(rule, params)
        nil -> Assignments.create_rule(org_id, params)
      end

    case result do
      {:ok, _rule} ->
        rules = Assignments.list_rules(org_id)

        {:noreply,
         socket
         |> put_flash(:info, "Assignment rule saved.")
         |> assign(:editing_rule, nil)
         |> assign(:form, to_form(Assignments.change_new_rule(%{"organization_id" => org_id})))
         |> assign_counts(rules, Assignments.list_events(org_id))
         |> stream(:rules, rules, reset: true)}

      {:error, changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  def handle_event("select_lead", %{"lead_id" => lead_id}, socket) do
    {:noreply, assign(socket, selected_lead_id: lead_id, simulation: nil)}
  end

  def handle_event("simulate", _params, socket) do
    org_id = socket.assigns.current_user.organization_id

    case selected_lead(socket) do
      nil ->
        {:noreply, put_flash(socket, :error, "Choose a lead to simulate.")}

      lead ->
        case Assignments.simulate_assignment(lead) do
          {:ok, simulation} ->
            events = Assignments.list_events(org_id)

            {:noreply,
             socket
             |> assign(:simulation, simulation)
             |> assign_counts(Assignments.list_rules(org_id), events)
             |> stream(:events, events, reset: true)}

          {:error, :no_eligible_rule} ->
            {:noreply,
             socket
             |> assign(:simulation, nil)
             |> put_flash(:error, "No active rule has an eligible caller for this lead.")}
        end
    end
  end

  def handle_event("assign", _params, socket) do
    org_id = socket.assigns.current_user.organization_id

    case selected_lead(socket) do
      nil ->
        {:noreply, put_flash(socket, :error, "Choose a lead to assign.")}

      lead ->
        case Assignments.assign_lead(lead,
               reason: "Assigned manually from assignment rules screen."
             ) do
          {:ok, assignment} ->
            rules = Assignments.list_rules(org_id)
            events = Assignments.list_events(org_id)

            {:noreply,
             socket
             |> put_flash(:info, "Assigned to #{assignment.assigned_user.name}.")
             |> assign_reference_data(org_id)
             |> assign_counts(rules, events)
             |> stream(:rules, rules, reset: true)
             |> stream(:events, events, reset: true)}

          {:error, :already_assigned} ->
            {:noreply, put_flash(socket, :error, "This lead is already assigned.")}

          {:error, :no_eligible_rule} ->
            {:noreply, put_flash(socket, :error, "No active rule has an eligible caller.")}

          {:error, _reason} ->
            {:noreply, put_flash(socket, :error, "Could not assign this lead.")}
        end
    end
  end

  defp assign_reference_data(socket, org_id) do
    assign(socket,
      teams: Accounts.list_teams(org_id),
      pipelines: Pipelines.list_pipelines(org_id),
      sources: Leads.list_sources(org_id),
      campaigns: Leads.list_campaigns(org_id),
      leads: Leads.list_leads(org_id, limit: 50)
    )
  end

  defp assign_counts(socket, rules, events) do
    assign(socket,
      active_rule_count: Enum.count(rules, & &1.active),
      event_count: length(events)
    )
  end

  defp selected_lead(%{assigns: %{selected_lead_id: id, leads: leads}}) when is_binary(id) do
    Enum.find(leads, &(&1.id == id))
  end

  defp selected_lead(_socket), do: nil

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={%{user: @current_user}}>
      <div class="space-y-8">
        <div class="flex flex-col justify-between gap-4 sm:flex-row sm:items-end">
          <div>
            <p class="text-sm font-bold uppercase tracking-[0.18em] text-emerald-600">
              Assignment automation
            </p>
            <h1 class="mt-2 text-3xl font-bold tracking-tight text-slate-950">
              Round-robin rules
            </h1>
            <p class="mt-2 text-sm text-slate-500">
              Route new leads to available telecallers with tenant-safe rules and event history.
            </p>
          </div>
          <button
            id="new-assignment-rule"
            phx-click="new"
            class="rounded-xl bg-slate-950 px-4 py-2.5 text-sm font-bold text-white transition hover:-translate-y-0.5 hover:bg-emerald-600"
          >
            New rule
          </button>
        </div>

        <section class="grid gap-4 lg:grid-cols-3">
          <div class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <p class="text-xs font-bold uppercase tracking-wide text-slate-400">Active rules</p>
            <p class="mt-2 text-3xl font-black text-slate-950">
              {@active_rule_count}
            </p>
          </div>
          <div class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <p class="text-xs font-bold uppercase tracking-wide text-slate-400">Available teams</p>
            <p class="mt-2 text-3xl font-black text-slate-950">{length(@teams)}</p>
          </div>
          <div class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <p class="text-xs font-bold uppercase tracking-wide text-slate-400">Recent events</p>
            <p class="mt-2 text-3xl font-black text-slate-950">
              {@event_count}
            </p>
          </div>
        </section>

        <div class="grid gap-6 xl:grid-cols-[1fr_420px]">
          <section id="assignment-rules" phx-update="stream" class="grid gap-4">
            <div
              id="assignment-rules-empty"
              class="hidden rounded-2xl border border-dashed border-slate-300 bg-white p-10 text-center text-sm text-slate-500 only:block"
            >
              No assignment rules yet. Create one to start automatic routing.
            </div>
            <article
              :for={{id, rule} <- @streams.rules}
              id={id}
              class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm transition hover:-translate-y-0.5 hover:shadow-md"
            >
              <div class="flex items-start justify-between gap-4">
                <div>
                  <div class="flex flex-wrap items-center gap-2">
                    <h2 class="text-lg font-bold text-slate-950">{rule.name}</h2>
                    <span class={[
                      "rounded-full px-2.5 py-1 text-xs font-bold",
                      if(rule.active,
                        do: "bg-emerald-50 text-emerald-700",
                        else: "bg-slate-100 text-slate-500"
                      )
                    ]}>
                      {if(rule.active, do: "Active", else: "Paused")}
                    </span>
                    <span class="rounded-full bg-slate-100 px-2.5 py-1 text-xs font-bold text-slate-700">
                      Priority {rule.priority}
                    </span>
                  </div>
                  <p class="mt-1 text-sm text-slate-500">
                    Team: {rule.team && rule.team.name} · Limit: {rule.max_active_leads_per_user ||
                      "No cap"}
                  </p>
                </div>
                <button
                  phx-click="edit"
                  phx-value-id={rule.id}
                  class="text-sm font-bold text-emerald-700 hover:text-emerald-900"
                >
                  Edit
                </button>
              </div>
              <div class="mt-4 flex flex-wrap gap-2 text-xs font-bold">
                <span class="rounded-full bg-slate-100 px-3 py-1 text-slate-700">
                  Pipeline: {(rule.filter_pipeline && rule.filter_pipeline.name) || "Any"}
                </span>
                <span class="rounded-full bg-slate-100 px-3 py-1 text-slate-700">
                  Source: {(rule.filter_lead_source && rule.filter_lead_source.name) || "Any"}
                </span>
                <span class="rounded-full bg-slate-100 px-3 py-1 text-slate-700">
                  Campaign: {(rule.filter_campaign && rule.filter_campaign.name) || "Any"}
                </span>
                <span class="rounded-full bg-slate-100 px-3 py-1 text-slate-700">
                  City: {rule.filter_city || "Any"}
                </span>
                <span class="rounded-full bg-slate-100 px-3 py-1 text-slate-700">
                  Priority: {rule.filter_priority || "Any"}
                </span>
              </div>
            </article>
          </section>

          <section class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <h2 class="text-lg font-bold text-slate-950">
              {if @editing_rule, do: "Edit rule", else: "Create rule"}
            </h2>
            <.form for={@form} id="assignment-rule-form" phx-submit="save" class="mt-5 space-y-4">
              <.input field={@form[:name]} label="Name" />
              <.input field={@form[:description]} label="Description" />
              <.input
                field={@form[:team_id]}
                type="select"
                label="Team"
                options={[{"Choose team", ""} | Enum.map(@teams, &{&1.name, &1.id})]}
              />
              <.input field={@form[:active]} type="checkbox" label="Active" />
              <.input field={@form[:priority]} type="number" label="Priority" />
              <.input
                field={@form[:max_active_leads_per_user]}
                type="number"
                label="Max active leads per caller"
              />
              <div class="border-t border-slate-100 pt-4">
                <p class="mb-3 text-sm font-bold text-slate-800">Filters</p>
                <div class="space-y-4">
                  <.input
                    field={@form[:filter_pipeline_id]}
                    type="select"
                    label="Pipeline"
                    options={[{"Any pipeline", ""} | Enum.map(@pipelines, &{&1.name, &1.id})]}
                  />
                  <.input
                    field={@form[:filter_lead_source_id]}
                    type="select"
                    label="Source"
                    options={[{"Any source", ""} | Enum.map(@sources, &{&1.name, &1.id})]}
                  />
                  <.input
                    field={@form[:filter_campaign_id]}
                    type="select"
                    label="Campaign"
                    options={[{"Any campaign", ""} | Enum.map(@campaigns, &{&1.name, &1.id})]}
                  />
                  <.input field={@form[:filter_city]} label="City" />
                  <.input
                    field={@form[:filter_priority]}
                    type="select"
                    label="Priority"
                    options={[{"Any priority", ""} | LeadFlow.Leads.Lead.priorities()]}
                  />
                </div>
              </div>
              <button
                id="save-assignment-rule"
                class="w-full rounded-xl bg-emerald-600 px-4 py-3 text-sm font-bold text-white transition hover:bg-emerald-700"
                type="submit"
              >
                Save rule
              </button>
            </.form>
          </section>
        </div>

        <section class="grid gap-6 xl:grid-cols-[420px_1fr]">
          <div class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <h2 class="text-lg font-bold text-slate-950">Test assignment</h2>
            <div class="mt-5 space-y-4">
              <form id="assignment-test-form" phx-change="select_lead">
                <label class="block text-sm font-semibold text-slate-700" for="assignment-test-lead">
                  Lead
                </label>
                <select
                  id="assignment-test-lead"
                  name="lead_id"
                  class="mt-2 w-full rounded-xl border border-slate-200 bg-white px-3 py-2 text-sm text-slate-900 shadow-sm focus:border-emerald-500 focus:outline-none focus:ring-2 focus:ring-emerald-100"
                >
                  <option value="">Choose lead</option>
                  <option
                    :for={lead <- @leads}
                    value={lead.id}
                    selected={lead.id == @selected_lead_id}
                  >
                    {lead.name} · {lead.pipeline_stage.name}
                  </option>
                </select>
              </form>
              <div :if={@simulation} class="rounded-xl bg-emerald-50 p-4 text-sm text-emerald-900">
                <p class="font-bold">{@simulation.rule.name}</p>
                <p class="mt-1">Next caller: {@simulation.user.name}</p>
              </div>
              <div class="grid grid-cols-2 gap-3">
                <button
                  id="simulate-assignment"
                  phx-click="simulate"
                  class="rounded-xl border border-slate-200 px-4 py-3 text-sm font-bold text-slate-700 transition hover:border-emerald-200 hover:text-emerald-700"
                >
                  Simulate
                </button>
                <button
                  id="run-assignment"
                  phx-click="assign"
                  class="rounded-xl bg-slate-950 px-4 py-3 text-sm font-bold text-white transition hover:bg-emerald-600"
                >
                  Assign now
                </button>
              </div>
            </div>
          </div>

          <div
            id="assignment-events"
            phx-update="stream"
            class="overflow-hidden rounded-2xl border border-slate-200 bg-white shadow-sm"
          >
            <div class="border-b border-slate-100 px-5 py-4">
              <h2 class="text-lg font-bold text-slate-950">Assignment event log</h2>
            </div>
            <div id="assignment-events-empty" class="hidden p-8 text-sm text-slate-500 only:block">
              No assignment events yet.
            </div>
            <article
              :for={{id, event} <- @streams.events}
              id={id}
              class="grid gap-3 border-b border-slate-100 p-5 text-sm md:grid-cols-[1fr_auto]"
            >
              <div>
                <div class="flex flex-wrap items-center gap-2">
                  <span class="rounded-full bg-slate-100 px-2.5 py-1 text-xs font-bold capitalize text-slate-700">
                    {event.event_type}
                  </span>
                  <span class="font-bold text-slate-950">{event.lead && event.lead.name}</span>
                </div>
                <p class="mt-1 text-slate-500">{event.reason}</p>
              </div>
              <div class="text-xs font-semibold text-slate-400">
                {Calendar.strftime(event.inserted_at, "%d %b %Y, %H:%M")}
              </div>
            </article>
          </div>
        </section>
      </div>
    </Layouts.app>
    """
  end
end
