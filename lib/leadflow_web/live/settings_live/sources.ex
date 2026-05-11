defmodule LeadFlowWeb.SettingsLive.Sources do
  use LeadFlowWeb, :live_view

  alias LeadFlow.Leads

  on_mount {LeadFlowWeb.UserAuth, :ensure_admin}

  def mount(_params, _session, socket) do
    org_id = socket.assigns.current_user.organization_id

    {:ok,
     socket
     |> assign(:source_form, to_form(Leads.change_source(%{"organization_id" => org_id})))
     |> assign(:campaign_form, to_form(Leads.change_campaign(%{"organization_id" => org_id})))
     |> assign(:sources, Leads.list_sources(org_id))
     |> assign(:campaigns, Leads.list_campaigns(org_id))}
  end

  def handle_event("save_source", %{"lead_source" => params}, socket) do
    org_id = socket.assigns.current_user.organization_id

    case Leads.create_source(org_id, params) do
      {:ok, _source} ->
        {:noreply,
         socket
         |> put_flash(:info, "Source created.")
         |> assign(:source_form, to_form(Leads.change_source(%{"organization_id" => org_id})))
         |> assign(:sources, Leads.list_sources(org_id))}

      {:error, changeset} ->
        {:noreply, assign(socket, source_form: to_form(changeset))}
    end
  end

  def handle_event("save_campaign", %{"campaign" => params}, socket) do
    org_id = socket.assigns.current_user.organization_id

    case Leads.create_campaign(org_id, params) do
      {:ok, _campaign} ->
        {:noreply,
         socket
         |> put_flash(:info, "Campaign created.")
         |> assign(:campaign_form, to_form(Leads.change_campaign(%{"organization_id" => org_id})))
         |> assign(:campaigns, Leads.list_campaigns(org_id))}

      {:error, changeset} ->
        {:noreply, assign(socket, campaign_form: to_form(changeset))}
    end
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={%{user: @current_user}}>
      <div class="space-y-8">
        <div>
          <p class="text-sm font-bold uppercase tracking-[0.18em] text-emerald-600">Lead settings</p>
          <h1 class="mt-2 text-3xl font-bold tracking-tight text-slate-950">Sources & campaigns</h1>
          <p class="mt-2 text-sm text-slate-500">
            Track where leads come from before import and integration phases.
          </p>
        </div>

        <div class="grid gap-6 lg:grid-cols-2">
          <section class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <h2 class="text-lg font-bold text-slate-950">Sources</h2>
            <div id="sources-list" class="mt-4 space-y-2">
              <div
                :for={source <- @sources}
                id={"source-#{source.id}"}
                class="rounded-xl bg-slate-50 px-4 py-3 text-sm font-semibold text-slate-800"
              >
                {source.name} · {source.kind}
              </div>
            </div>
            <.form for={@source_form} id="source-form" phx-submit="save_source" class="mt-5 space-y-4">
              <.input field={@source_form[:name]} label="Source name" />
              <.input field={@source_form[:kind]} label="Kind" />
              <button
                class="w-full rounded-xl bg-emerald-600 px-4 py-3 text-sm font-bold text-white"
                type="submit"
              >
                Save source
              </button>
            </.form>
          </section>

          <section class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <h2 class="text-lg font-bold text-slate-950">Campaigns</h2>
            <div id="campaigns-list" class="mt-4 space-y-2">
              <div
                :for={campaign <- @campaigns}
                id={"campaign-#{campaign.id}"}
                class="rounded-xl bg-slate-50 px-4 py-3 text-sm font-semibold text-slate-800"
              >
                {campaign.name}
              </div>
            </div>
            <.form
              for={@campaign_form}
              id="campaign-form"
              phx-submit="save_campaign"
              class="mt-5 space-y-4"
            >
              <.input field={@campaign_form[:name]} label="Campaign name" />
              <.input
                field={@campaign_form[:lead_source_id]}
                type="select"
                label="Source"
                options={Enum.map(@sources, &{&1.name, &1.id})}
              />
              <button
                class="w-full rounded-xl bg-slate-950 px-4 py-3 text-sm font-bold text-white"
                type="submit"
              >
                Save campaign
              </button>
            </.form>
          </section>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
