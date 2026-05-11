defmodule LeadFlowWeb.LeadsLive.Import do
  use LeadFlowWeb, :live_view

  alias LeadFlow.Leads

  on_mount {LeadFlowWeb.UserAuth, :ensure_admin}

  @default_mapping %{
    "name" => "name",
    "phone" => "phone",
    "email" => "email",
    "company" => "company",
    "city" => "city",
    "priority" => "priority"
  }

  def mount(_params, _session, socket) do
    org_id = socket.assigns.current_user.organization_id

    {:ok,
     socket
     |> allow_upload(:csv, accept: ~w(.csv), max_entries: 1, max_file_size: 2_000_000)
     |> assign(:mapping_form, to_form(@default_mapping, as: :mapping))
     |> assign(:preview_import, nil)
     |> assign(:imports, Leads.list_imports(org_id))}
  end

  def handle_event("validate", _params, socket), do: {:noreply, socket}

  def handle_event("preview", %{"mapping" => mapping}, socket) do
    uploaded =
      consume_uploaded_entries(socket, :csv, fn %{path: path}, entry ->
        {:ok, {entry.client_name, File.read!(path)}}
      end)

    case uploaded do
      [{filename, content}] ->
        org_id = socket.assigns.current_user.organization_id

        case Leads.preview_lead_import(
               org_id,
               socket.assigns.current_user,
               filename,
               content,
               mapping
             ) do
          {:ok, import} ->
            {:noreply,
             socket
             |> put_flash(:info, "Import preview is ready.")
             |> assign(:mapping_form, to_form(mapping, as: :mapping))
             |> assign(:preview_import, import)
             |> assign(:imports, Leads.list_imports(org_id))}

          {:error, changeset} ->
            {:noreply, put_flash(socket, :error, preview_error(changeset))}
        end

      [] ->
        {:noreply, put_flash(socket, :error, "Choose a CSV file before previewing.")}
    end
  end

  def handle_event("import", %{"id" => id}, socket) do
    org_id = socket.assigns.current_user.organization_id
    import = Leads.get_import!(org_id, id)

    case Leads.import_previewed_leads(import, socket.assigns.current_user) do
      {:ok, import} ->
        {:noreply,
         socket
         |> put_flash(:info, "Imported #{import.imported_rows} leads.")
         |> assign(:preview_import, import)
         |> assign(:imports, Leads.list_imports(org_id))}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Could not import previewed leads.")}
    end
  end

  defp preview_error(changeset) do
    changeset.errors
    |> Keyword.values()
    |> List.first()
    |> case do
      {message, _opts} -> message
      _ -> "Could not preview import."
    end
  end

  defp preview_rows(nil), do: []
  defp preview_rows(import), do: get_in(import.preview_rows, ["rows"]) || []
  defp headers(nil), do: []
  defp headers(import), do: get_in(import.preview_rows, ["headers"]) || []

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={%{user: @current_user}}>
      <div class="space-y-8">
        <div class="flex flex-col justify-between gap-4 sm:flex-row sm:items-end">
          <div>
            <p class="text-sm font-bold uppercase tracking-[0.18em] text-emerald-600">
              Lead import
            </p>
            <h1 class="mt-2 text-3xl font-bold tracking-tight text-slate-950">CSV import</h1>
            <p class="mt-2 text-sm text-slate-500">
              Upload leads, map headers, preview validation, and import only clean rows.
            </p>
          </div>
          <.link
            navigate={~p"/leads"}
            class="rounded-xl border border-slate-200 bg-white px-4 py-2.5 text-sm font-bold text-slate-700 transition hover:border-emerald-300 hover:text-emerald-700"
          >
            Back to leads
          </.link>
        </div>

        <div class="grid gap-6 xl:grid-cols-[420px_1fr]">
          <section class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <h2 class="text-lg font-bold text-slate-950">Upload and map</h2>
            <.form
              for={@mapping_form}
              id="lead-import-form"
              phx-change="validate"
              phx-submit="preview"
              class="mt-5 space-y-4"
            >
              <.live_file_input
                upload={@uploads.csv}
                class="w-full rounded-xl border border-dashed border-slate-300 px-3 py-3 text-sm"
              />
              <div class="grid gap-3 sm:grid-cols-2">
                <.input field={@mapping_form[:name]} label="Name column" />
                <.input field={@mapping_form[:phone]} label="Phone column" />
                <.input field={@mapping_form[:email]} label="Email column" />
                <.input field={@mapping_form[:company]} label="Company column" />
                <.input field={@mapping_form[:city]} label="City column" />
                <.input field={@mapping_form[:priority]} label="Priority column" />
              </div>
              <button
                id="preview-import"
                class="w-full rounded-xl bg-emerald-600 px-4 py-3 text-sm font-bold text-white transition hover:bg-emerald-700"
                type="submit"
              >
                Preview import
              </button>
            </.form>
          </section>

          <section class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <div class="flex items-start justify-between gap-4">
              <div>
                <h2 class="text-lg font-bold text-slate-950">Preview</h2>
                <p class="mt-1 text-sm text-slate-500">
                  Headers: {Enum.join(headers(@preview_import), ", ")}
                </p>
              </div>
              <button
                :if={@preview_import && @preview_import.status == "previewed"}
                id="commit-import"
                phx-click="import"
                phx-value-id={@preview_import.id}
                class="rounded-xl bg-slate-950 px-4 py-2.5 text-sm font-bold text-white transition hover:bg-emerald-600"
              >
                Import valid rows
              </button>
            </div>

            <div :if={@preview_import} class="mt-5 grid gap-3 sm:grid-cols-4">
              <.metric label="Total" value={@preview_import.total_rows} />
              <.metric label="Valid" value={@preview_import.valid_rows} />
              <.metric label="Duplicate" value={@preview_import.duplicate_rows} />
              <.metric label="Invalid" value={@preview_import.invalid_rows} />
            </div>

            <div class="mt-5 overflow-hidden rounded-xl border border-slate-200">
              <table class="w-full text-left text-sm">
                <thead class="bg-slate-50 text-xs uppercase tracking-wide text-slate-500">
                  <tr>
                    <th class="px-4 py-3">Row</th>
                    <th class="px-4 py-3">Lead</th>
                    <th class="px-4 py-3">Status</th>
                    <th class="px-4 py-3">Issues</th>
                  </tr>
                </thead>
                <tbody class="divide-y divide-slate-100">
                  <tr :if={preview_rows(@preview_import) == []}>
                    <td colspan="4" class="px-4 py-8 text-center text-sm text-slate-500">
                      Upload a CSV to see a validation preview.
                    </td>
                  </tr>
                  <tr :for={row <- preview_rows(@preview_import)}>
                    <td class="px-4 py-3 font-semibold text-slate-500">{row["row_number"]}</td>
                    <td class="px-4 py-3">
                      <div class="font-bold text-slate-900">{row["attrs"]["name"]}</div>
                      <div class="text-xs text-slate-500">
                        {row["attrs"]["phone"] || "No phone"} · {row["attrs"]["email"] || "No email"}
                      </div>
                    </td>
                    <td class="px-4 py-3">
                      <span class={[
                        "rounded-full px-2.5 py-1 text-xs font-bold capitalize",
                        row["status"] == "valid" && "bg-emerald-50 text-emerald-700",
                        row["status"] == "duplicate" && "bg-amber-50 text-amber-700",
                        row["status"] == "invalid" && "bg-rose-50 text-rose-700"
                      ]}>
                        {row["status"]}
                      </span>
                    </td>
                    <td class="px-4 py-3 text-xs text-slate-500">
                      {Enum.join(row["errors"] || [], ", ")}
                    </td>
                  </tr>
                </tbody>
              </table>
            </div>
          </section>
        </div>

        <section class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
          <h2 class="text-lg font-bold text-slate-950">Import history</h2>
          <div id="lead-imports" class="mt-4 divide-y divide-slate-100">
            <div :if={@imports == []} class="py-8 text-center text-sm text-slate-500">
              No imports yet.
            </div>
            <div
              :for={import <- @imports}
              id={"lead-import-#{import.id}"}
              class="grid gap-3 py-4 text-sm md:grid-cols-[1fr_auto]"
            >
              <div>
                <p class="font-bold text-slate-950">{import.filename}</p>
                <p class="mt-1 text-slate-500">
                  {import.valid_rows} valid · {import.duplicate_rows} duplicate · {import.invalid_rows} invalid · {import.imported_rows} imported
                </p>
              </div>
              <span class="rounded-full bg-slate-100 px-3 py-1 text-xs font-bold capitalize text-slate-700">
                {import.status}
              </span>
            </div>
          </div>
        </section>
      </div>
    </Layouts.app>
    """
  end

  attr :label, :string, required: true
  attr :value, :integer, required: true

  def metric(assigns) do
    ~H"""
    <div class="rounded-xl bg-slate-50 p-4">
      <p class="text-xs font-bold uppercase tracking-wide text-slate-400">{@label}</p>
      <p class="mt-2 text-2xl font-black text-slate-950">{@value}</p>
    </div>
    """
  end
end
