defmodule LeadFlow.Pipelines do
  @moduledoc "Tenant configurable sales pipelines and stages."

  import Ecto.Query

  alias Ecto.Multi
  alias LeadFlow.Pipelines.{Pipeline, PipelineStage}
  alias LeadFlow.Repo

  @default_stages [
    %{name: "New", category: "new", color: "emerald"},
    %{name: "Contacting", category: "active", color: "blue"},
    %{name: "Follow-up", category: "follow_up", color: "amber"},
    %{name: "Won", category: "won", color: "green"},
    %{name: "Lost", category: "lost", color: "rose"}
  ]

  def list_pipelines(organization_id) do
    Pipeline
    |> where([p], p.organization_id == ^organization_id)
    |> preload(:stages)
    |> order_by([p], asc: p.name)
    |> Repo.all()
    |> Enum.map(&sort_stages/1)
  end

  def get_pipeline!(organization_id, id) do
    Pipeline
    |> where([p], p.organization_id == ^organization_id and p.id == ^id)
    |> preload(:stages)
    |> Repo.one!()
    |> sort_stages()
  end

  def get_default_pipeline!(organization_id) do
    Pipeline
    |> where([p], p.organization_id == ^organization_id and p.default == true)
    |> preload(:stages)
    |> Repo.one!()
    |> sort_stages()
  end

  def create_pipeline(organization_id, attrs) do
    attrs = Map.put(attrs, "organization_id", organization_id)
    %Pipeline{} |> Pipeline.changeset(attrs) |> Repo.insert()
  end

  def update_pipeline(%Pipeline{} = pipeline, attrs) do
    pipeline |> Pipeline.changeset(attrs) |> Repo.update()
  end

  def change_pipeline(%Pipeline{} = pipeline, attrs \\ %{}),
    do: Pipeline.changeset(pipeline, attrs)

  def change_new_pipeline(attrs \\ %{}), do: Pipeline.changeset(%Pipeline{}, attrs)

  def get_stage!(organization_id, id) do
    Repo.get_by!(PipelineStage, id: id, organization_id: organization_id)
  end

  def create_stage(%Pipeline{} = pipeline, attrs) do
    attrs =
      attrs
      |> Map.put("organization_id", pipeline.organization_id)
      |> Map.put("pipeline_id", pipeline.id)

    %PipelineStage{} |> PipelineStage.changeset(attrs) |> Repo.insert()
  end

  def update_stage(%PipelineStage{} = stage, attrs) do
    stage |> PipelineStage.changeset(attrs) |> Repo.update()
  end

  def change_stage(%PipelineStage{} = stage, attrs \\ %{}),
    do: PipelineStage.changeset(stage, attrs)

  def reorder_stages(organization_id, pipeline_id, ordered_stage_ids)
      when is_list(ordered_stage_ids) do
    stages =
      PipelineStage
      |> where(
        [s],
        s.organization_id == ^organization_id and s.pipeline_id == ^pipeline_id
      )
      |> Repo.all()

    known_ids = MapSet.new(stages, & &1.id)
    ordered_ids = MapSet.new(ordered_stage_ids)

    if MapSet.equal?(known_ids, ordered_ids) && length(ordered_stage_ids) == length(stages) do
      by_id = Map.new(stages, &{&1.id, &1})
      offset = length(stages) + 1_000

      Multi.new()
      |> Multi.update_all(
        :temporary_positions,
        from(s in PipelineStage,
          where:
            s.organization_id == ^organization_id and s.pipeline_id == ^pipeline_id and
              s.id in ^ordered_stage_ids
        ),
        inc: [position: offset]
      )
      |> then(fn multi ->
        ordered_stage_ids
        |> Enum.with_index()
        |> Enum.reduce(multi, fn {stage_id, index}, multi ->
          stage = Map.fetch!(by_id, stage_id)
          shifted_stage = %{stage | position: stage.position + offset}

          Multi.update(
            multi,
            {:stage, stage_id},
            PipelineStage.changeset(shifted_stage, %{position: index})
          )
        end)
      end)
      |> Repo.transaction()
    else
      {:error, :invalid_stage_order}
    end
  end

  def ensure_default_pipeline(organization_id) do
    case Repo.one(
           from p in Pipeline, where: p.organization_id == ^organization_id and p.default == true
         ) do
      %Pipeline{} = pipeline -> {:ok, get_pipeline!(organization_id, pipeline.id)}
      nil -> create_default_pipeline(organization_id)
    end
  end

  defp create_default_pipeline(organization_id) do
    Multi.new()
    |> Multi.insert(
      :pipeline,
      Pipeline.changeset(%Pipeline{}, %{
        organization_id: organization_id,
        name: "Default Sales Pipeline",
        default: true
      })
    )
    |> then(fn multi ->
      @default_stages
      |> Enum.with_index()
      |> Enum.reduce(multi, fn {stage_attrs, index}, multi ->
        Multi.insert(multi, {:stage, index}, fn %{pipeline: pipeline} ->
          attrs =
            Map.merge(stage_attrs, %{
              organization_id: organization_id,
              pipeline_id: pipeline.id,
              position: index
            })

          PipelineStage.changeset(%PipelineStage{}, attrs)
        end)
      end)
    end)
    |> Repo.transaction()
    |> case do
      {:ok, %{pipeline: pipeline}} -> {:ok, get_pipeline!(organization_id, pipeline.id)}
      {:error, _step, changeset, _changes} -> {:error, changeset}
    end
  end

  defp sort_stages(%Pipeline{} = pipeline) do
    %{pipeline | stages: Enum.sort_by(pipeline.stages, & &1.position)}
  end
end
