defmodule LeadFlowWeb.PipelinesLive.Index do
  use LeadFlowWeb, :live_view

  alias LeadFlow.Pipelines
  alias LeadFlow.Pipelines.{Pipeline, PipelineStage}

  on_mount {LeadFlowWeb.UserAuth, :ensure_admin}

  def mount(_params, _session, socket) do
    org_id = socket.assigns.current_user.organization_id
    pipelines = Pipelines.list_pipelines(org_id)

    {:ok,
     socket
     |> assign(:editing_pipeline, nil)
     |> assign(:editing_stage, nil)
     |> assign(:stage_form, nil)
     |> assign(:form, to_form(Pipelines.change_new_pipeline(%{"organization_id" => org_id})))
     |> stream(:pipelines, pipelines)}
  end

  def handle_event("new", _params, socket) do
    org_id = socket.assigns.current_user.organization_id

    {:noreply,
     socket
     |> assign(:editing_pipeline, nil)
     |> assign(:form, to_form(Pipelines.change_new_pipeline(%{"organization_id" => org_id})))}
  end

  def handle_event("edit", %{"id" => id}, socket) do
    pipeline = Pipelines.get_pipeline!(socket.assigns.current_user.organization_id, id)

    {:noreply,
     socket
     |> assign(:editing_pipeline, pipeline)
     |> assign(:form, to_form(Pipelines.change_pipeline(pipeline)))}
  end

  def handle_event("edit_stage", %{"id" => id}, socket) do
    stage = Pipelines.get_stage!(socket.assigns.current_user.organization_id, id)

    {:noreply,
     socket
     |> assign(:editing_stage, stage)
     |> assign(:stage_form, to_form(Pipelines.change_stage(stage)))}
  end

  def handle_event("save_stage", %{"pipeline_stage" => params}, socket) do
    org_id = socket.assigns.current_user.organization_id

    case socket.assigns.editing_stage do
      %PipelineStage{} = stage ->
        case Pipelines.update_stage(stage, params) do
          {:ok, stage} ->
            {:noreply,
             socket
             |> put_flash(:info, "Stage saved.")
             |> assign(:editing_stage, nil)
             |> assign(:stage_form, nil)
             |> stream_insert(:pipelines, Pipelines.get_pipeline!(org_id, stage.pipeline_id))}

          {:error, changeset} ->
            {:noreply, assign(socket, stage_form: to_form(changeset))}
        end

      nil ->
        {:noreply, put_flash(socket, :error, "Select a stage first.")}
    end
  end

  def handle_event("save", %{"pipeline" => params}, socket) do
    org_id = socket.assigns.current_user.organization_id

    result =
      case socket.assigns.editing_pipeline do
        %Pipeline{} = pipeline -> Pipelines.update_pipeline(pipeline, params)
        nil -> Pipelines.create_pipeline(org_id, params)
      end

    case result do
      {:ok, pipeline} ->
        pipeline = Pipelines.get_pipeline!(org_id, pipeline.id)

        {:noreply,
         socket
         |> put_flash(:info, "Pipeline saved.")
         |> assign(:editing_pipeline, nil)
         |> assign(:form, to_form(Pipelines.change_new_pipeline(%{"organization_id" => org_id})))
         |> stream_insert(:pipelines, pipeline)}

      {:error, changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  def handle_event("add_stage", %{"pipeline-id" => pipeline_id}, socket) do
    pipeline = Pipelines.get_pipeline!(socket.assigns.current_user.organization_id, pipeline_id)
    position = Enum.count(pipeline.stages)

    case Pipelines.create_stage(pipeline, %{
           "name" => "New stage",
           "category" => "active",
           "position" => position
         }) do
      {:ok, _stage} ->
        {:noreply,
         stream_insert(
           socket,
           :pipelines,
           Pipelines.get_pipeline!(pipeline.organization_id, pipeline.id)
         )}

      {:error, changeset} ->
        {:noreply, put_flash(socket, :error, "Could not add stage: #{inspect(changeset.errors)}")}
    end
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={%{user: @current_user}}>
      <div class="space-y-8">
        <div class="flex flex-col justify-between gap-4 sm:flex-row sm:items-end">
          <div>
            <p class="text-sm font-bold uppercase tracking-[0.18em] text-emerald-600">
              CRM configuration
            </p>
            <h1 class="mt-2 text-3xl font-bold tracking-tight text-slate-950">Pipelines</h1>
            <p class="mt-2 text-sm text-slate-500">
              Configure tenant-specific sales stages while preserving stable analytics categories.
            </p>
          </div>
          <button
            id="new-pipeline"
            phx-click="new"
            class="rounded-xl bg-slate-950 px-4 py-2.5 text-sm font-bold text-white transition hover:-translate-y-0.5 hover:bg-emerald-600"
          >
            New pipeline
          </button>
        </div>

        <div class="grid gap-6 xl:grid-cols-[1fr_420px]">
          <section id="pipelines" phx-update="stream" class="grid gap-4">
            <div
              id="pipelines-empty"
              class="hidden rounded-2xl border border-dashed border-slate-300 bg-white p-10 text-center text-slate-500 only:block"
            >
              No pipelines yet.
            </div>
            <article
              :for={{id, pipeline} <- @streams.pipelines}
              id={id}
              class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm"
            >
              <div class="flex items-start justify-between gap-4">
                <div>
                  <h2 class="text-lg font-bold text-slate-950">{pipeline.name}</h2>
                  <p class="mt-1 text-sm text-slate-500">
                    {pipeline.description || "No description"}
                  </p>
                </div>
                <button
                  phx-click="edit"
                  phx-value-id={pipeline.id}
                  class="text-sm font-bold text-emerald-700"
                >
                  Edit
                </button>
              </div>
              <div class="mt-5 flex flex-wrap gap-2">
                <button
                  :for={stage <- pipeline.stages}
                  phx-click="edit_stage"
                  phx-value-id={stage.id}
                  class="rounded-full bg-slate-100 px-3 py-1 text-xs font-bold text-slate-700 transition hover:bg-emerald-50 hover:text-emerald-700"
                >
                  {stage.position + 1}. {stage.name} · {stage.category}
                </button>
              </div>
              <button
                phx-click="add_stage"
                phx-value-pipeline-id={pipeline.id}
                class="mt-4 text-xs font-bold text-emerald-700"
              >
                + Add stage
              </button>
            </article>
          </section>

          <section class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <h2 class="text-lg font-bold text-slate-950">
              {if @editing_pipeline, do: "Edit pipeline", else: "Create pipeline"}
            </h2>
            <.form for={@form} id="pipeline-form" phx-submit="save" class="mt-5 space-y-4">
              <.input field={@form[:name]} label="Name" />
              <.input field={@form[:description]} label="Description" />
              <.input field={@form[:default]} type="checkbox" label="Default pipeline" />
              <.input field={@form[:active]} type="checkbox" label="Active" />
              <button
                id="save-pipeline"
                class="w-full rounded-xl bg-emerald-600 px-4 py-3 text-sm font-bold text-white transition hover:bg-emerald-700"
                type="submit"
              >
                Save pipeline
              </button>
            </.form>

            <div :if={@stage_form} class="mt-6 border-t border-slate-100 pt-6">
              <h2 class="text-lg font-bold text-slate-950">Edit stage</h2>
              <.form for={@stage_form} id="stage-form" phx-submit="save_stage" class="mt-5 space-y-4">
                <.input field={@stage_form[:name]} label="Stage name" />
                <.input
                  field={@stage_form[:category]}
                  type="select"
                  label="Analytics category"
                  options={PipelineStage.categories()}
                />
                <.input field={@stage_form[:position]} type="number" label="Position" />
                <.input field={@stage_form[:color]} label="Color token" />
                <.input field={@stage_form[:active]} type="checkbox" label="Active" />
                <button
                  id="save-stage"
                  class="w-full rounded-xl bg-slate-950 px-4 py-3 text-sm font-bold text-white transition hover:bg-emerald-700"
                  type="submit"
                >
                  Save stage
                </button>
              </.form>
            </div>
          </section>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
