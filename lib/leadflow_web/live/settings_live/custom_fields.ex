defmodule LeadFlowWeb.SettingsLive.CustomFields do
  use LeadFlowWeb, :live_view

  alias LeadFlow.Leads
  alias LeadFlow.Leads.CustomFieldDefinition

  on_mount {LeadFlowWeb.UserAuth, :ensure_admin}

  def mount(_params, _session, socket) do
    org_id = socket.assigns.current_user.organization_id

    {:ok,
     socket
     |> assign(
       :form,
       to_form(Leads.change_custom_field_definition(%{"organization_id" => org_id}))
     )
     |> stream(:fields, Leads.list_custom_field_definitions(org_id))}
  end

  def handle_event("save", %{"custom_field_definition" => params}, socket) do
    org_id = socket.assigns.current_user.organization_id

    case Leads.create_custom_field_definition(org_id, params) do
      {:ok, field} ->
        {:noreply,
         socket
         |> put_flash(:info, "Custom field created.")
         |> assign(
           :form,
           to_form(Leads.change_custom_field_definition(%{"organization_id" => org_id}))
         )
         |> stream_insert(:fields, field)}

      {:error, changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={%{user: @current_user}}>
      <div class="space-y-8">
        <div>
          <p class="text-sm font-bold uppercase tracking-[0.18em] text-emerald-600">Lead settings</p>
          <h1 class="mt-2 text-3xl font-bold tracking-tight text-slate-950">Custom fields</h1>
          <p class="mt-2 text-sm text-slate-500">
            Define tenant-specific lead fields without code changes.
          </p>
        </div>

        <div class="grid gap-6 xl:grid-cols-[1fr_420px]">
          <section id="custom-fields" phx-update="stream" class="grid gap-4">
            <div
              id="custom-fields-empty"
              class="hidden rounded-2xl border border-dashed border-slate-300 bg-white p-10 text-center text-slate-500 only:block"
            >
              No custom fields yet.
            </div>
            <article
              :for={{id, field} <- @streams.fields}
              id={id}
              class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm"
            >
              <div class="flex items-start justify-between gap-4">
                <div>
                  <h2 class="font-bold text-slate-950">{field.name}</h2>
                  <p class="mt-1 text-sm text-slate-500">
                    Key: {field.key} · Type: {field.field_type}
                  </p>
                </div>
                <span class={[
                  "rounded-full px-2.5 py-1 text-xs font-bold",
                  if(field.required,
                    do: "bg-amber-50 text-amber-700",
                    else: "bg-slate-100 text-slate-600"
                  )
                ]}>
                  {if(field.required, do: "Required", else: "Optional")}
                </span>
              </div>
            </article>
          </section>

          <section class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <h2 class="text-lg font-bold text-slate-950">Create field</h2>
            <.form for={@form} id="custom-field-form" phx-submit="save" class="mt-5 space-y-4">
              <.input field={@form[:name]} label="Name" />
              <.input field={@form[:key]} label="Key" />
              <.input
                field={@form[:field_type]}
                type="select"
                label="Type"
                options={CustomFieldDefinition.types()}
              />
              <.input field={@form[:position]} type="number" label="Position" />
              <.input field={@form[:required]} type="checkbox" label="Required" />
              <.input field={@form[:active]} type="checkbox" label="Active" />
              <button
                id="save-custom-field"
                class="w-full rounded-xl bg-emerald-600 px-4 py-3 text-sm font-bold text-white transition hover:bg-emerald-700"
                type="submit"
              >
                Save field
              </button>
            </.form>
          </section>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
