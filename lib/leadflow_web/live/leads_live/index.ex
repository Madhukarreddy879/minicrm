defmodule LeadFlowWeb.LeadsLive.Index do
  use LeadFlowWeb, :live_view

  alias LeadFlow.Leads
  alias LeadFlow.Accounts
  alias LeadFlow.Pipelines

  on_mount {LeadFlowWeb.UserAuth, :ensure_admin}

  def mount(_params, _session, socket) do
    org_id = socket.assigns.current_user.organization_id
    Pipelines.ensure_default_pipeline(org_id)
    leads = Leads.list_leads(org_id)
    pipeline = Pipelines.get_default_pipeline!(org_id)

    {:ok,
     socket
     |> assign(:stages, pipeline.stages)
     |> assign(:sources, Leads.list_sources(org_id))
     |> assign(:campaigns, Leads.list_campaigns(org_id))
     |> assign(:teams, Accounts.list_teams(org_id))
     |> assign(
       :search_form,
       to_form(
         %{
           "search" => "",
           "stage_id" => "",
           "source_id" => "",
           "campaign_id" => "",
           "team_id" => "",
           "from_date" => "",
           "to_date" => ""
         },
         as: :filters
       )
     )
     |> assign(:form, to_form(Leads.change_new_lead(%{"organization_id" => org_id})))
     |> stream(:leads, leads)}
  end

  def handle_event("filter", %{"filters" => filters}, socket) do
    org_id = socket.assigns.current_user.organization_id

    leads =
      Leads.list_leads(org_id,
        search: filters["search"],
        stage_id: filters["stage_id"],
        source_id: filters["source_id"],
        campaign_id: filters["campaign_id"],
        team_id: filters["team_id"],
        from_date: filters["from_date"],
        to_date: filters["to_date"]
      )

    {:noreply,
     socket
     |> assign(:search_form, to_form(filters, as: :filters))
     |> stream(:leads, leads, reset: true)}
  end

  def handle_event("save", %{"lead" => params}, socket) do
    org_id = socket.assigns.current_user.organization_id

    case Leads.create_lead(org_id, params, socket.assigns.current_user) do
      {:ok, lead} ->
        {:noreply,
         socket
         |> put_flash(:info, "Lead created.")
         |> assign(:form, to_form(Leads.change_new_lead(%{"organization_id" => org_id})))
         |> stream_insert(:leads, lead, at: 0)}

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
            <p class="text-sm font-bold uppercase tracking-[0.18em] text-emerald-600">Lead intake</p>
            <h1 class="mt-2 text-3xl font-bold tracking-tight text-slate-950">Leads</h1>
            <p class="mt-2 text-sm text-slate-500">
              Create and scan tenant-scoped leads before assignment automation is enabled.
            </p>
          </div>
        </div>

        <div class="grid gap-6 xl:grid-cols-[1fr_420px]">
          <section class="overflow-hidden rounded-2xl border border-slate-200 bg-white shadow-sm">
            <.form
              for={@search_form}
              id="lead-filter-form"
              phx-change="filter"
              class="border-b border-slate-100 p-4"
            >
              <div class="grid gap-3 md:grid-cols-3 xl:grid-cols-4">
                <.input
                  field={@search_form[:search]}
                  label="Search leads"
                  placeholder="Name, phone, or email"
                />
                <.input
                  field={@search_form[:stage_id]}
                  type="select"
                  label="Stage"
                  options={[{"All stages", ""} | Enum.map(@stages, &{&1.name, &1.id})]}
                />
                <.input
                  field={@search_form[:source_id]}
                  type="select"
                  label="Source"
                  options={[{"All sources", ""} | Enum.map(@sources, &{&1.name, &1.id})]}
                />
                <.input
                  field={@search_form[:campaign_id]}
                  type="select"
                  label="Campaign"
                  options={[{"All campaigns", ""} | Enum.map(@campaigns, &{&1.name, &1.id})]}
                />
                <.input
                  field={@search_form[:team_id]}
                  type="select"
                  label="Team"
                  options={[{"All teams", ""} | Enum.map(@teams, &{&1.name, &1.id})]}
                />
                <.input field={@search_form[:from_date]} type="date" label="From" />
                <.input field={@search_form[:to_date]} type="date" label="To" />
              </div>
            </.form>
            <div id="leads" phx-update="stream" class="divide-y divide-slate-100">
              <div id="leads-empty" class="hidden p-10 text-center text-sm text-slate-500 only:block">
                No leads yet. Add the first lead from the form.
              </div>
              <article
                :for={{id, lead} <- @streams.leads}
                id={id}
                class="grid gap-4 p-5 transition hover:bg-slate-50 md:grid-cols-[1fr_auto] md:items-center"
              >
                <div>
                  <div class="flex flex-wrap items-center gap-2">
                    <.link
                      navigate={~p"/leads/#{lead.id}"}
                      class="font-bold text-slate-950 hover:text-emerald-700"
                    >
                      {lead.name}
                    </.link>
                    <span class="rounded-full bg-emerald-50 px-2.5 py-1 text-xs font-bold text-emerald-700">
                      {lead.pipeline_stage.name}
                    </span>
                    <span class="rounded-full bg-slate-100 px-2.5 py-1 text-xs font-bold capitalize text-slate-700">
                      {lead.priority}
                    </span>
                  </div>
                  <p class="mt-1 text-sm text-slate-500">
                    {lead.phone || "No phone"} · {lead.email || "No email"} · {lead.city || "No city"}
                  </p>
                </div>
                <div class="text-right text-xs font-semibold text-slate-400">
                  {Calendar.strftime(lead.inserted_at, "%d %b %Y")}
                </div>
              </article>
            </div>
          </section>

          <section class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <h2 class="text-lg font-bold text-slate-950">Create lead</h2>
            <.form for={@form} id="lead-form" phx-submit="save" class="mt-5 space-y-4">
              <.input field={@form[:name]} label="Name" />
              <.input field={@form[:phone]} label="Phone" />
              <.input field={@form[:email]} type="email" label="Email" />
              <.input field={@form[:company]} label="Company" />
              <.input field={@form[:city]} label="City" />
              <.input
                field={@form[:lead_source_id]}
                type="select"
                label="Source"
                options={[{"No source", ""} | Enum.map(@sources, &{&1.name, &1.id})]}
              />
              <.input
                field={@form[:campaign_id]}
                type="select"
                label="Campaign"
                options={[{"No campaign", ""} | Enum.map(@campaigns, &{&1.name, &1.id})]}
              />
              <.input
                field={@form[:priority]}
                type="select"
                label="Priority"
                options={LeadFlow.Leads.Lead.priorities()}
              />
              <button
                id="save-lead"
                class="w-full rounded-xl bg-emerald-600 px-4 py-3 text-sm font-bold text-white transition hover:bg-emerald-700"
                type="submit"
              >
                Save lead
              </button>
            </.form>
          </section>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
