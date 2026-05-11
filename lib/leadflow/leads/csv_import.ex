defmodule LeadFlow.Leads.CSVImport do
  @moduledoc false

  def parse(content) when is_binary(content) do
    rows =
      content
      |> String.trim_leading("\uFEFF")
      |> parse_rows()
      |> Enum.reject(&Enum.all?(&1, fn value -> String.trim(value) == "" end))

    case rows do
      [] ->
        {:error, "CSV file is empty"}

      [headers | data_rows] ->
        headers = Enum.map(headers, &String.trim/1)

        if Enum.any?(headers, &(&1 == "")) do
          {:error, "CSV headers cannot be blank"}
        else
          mapped_rows =
            Enum.map(data_rows, fn row ->
              headers
              |> Enum.with_index()
              |> Map.new(fn {header, index} ->
                {header, Enum.at(row, index, "") |> String.trim()}
              end)
            end)

          {:ok, %{headers: headers, rows: mapped_rows}}
        end
    end
  end

  defp parse_rows(content) do
    content
    |> String.graphemes()
    |> Enum.reduce({[[]], "", false}, &parse_char/2)
    |> then(fn {rows, field, _quoted?} -> append_field(rows, field) end)
    |> Enum.reverse()
    |> Enum.map(&Enum.reverse/1)
  end

  defp parse_char("\"", {rows, field, false}), do: {rows, field, true}
  defp parse_char("\"", {rows, field, true}), do: {rows, field, false}
  defp parse_char(",", {rows, field, false}), do: {append_field(rows, field), "", false}
  defp parse_char("\n", {rows, field, false}), do: {new_row(rows, field), "", false}
  defp parse_char("\r", state), do: state
  defp parse_char(char, {rows, field, quoted?}), do: {rows, field <> char, quoted?}

  defp append_field([row | rest], field), do: [[field | row] | rest]
  defp new_row(rows, field), do: [[] | append_field(rows, field)]
end
