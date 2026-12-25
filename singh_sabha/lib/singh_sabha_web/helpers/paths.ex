defmodule SinghSabhaWeb.Helpers.Path do
  use SinghSabhaWeb, :verified_routes

  def calendar(query, opts \\ []) do
    view = Keyword.get(opts, :view, query.view)
    date = Keyword.get(opts, :date, query.date)

    filters = Keyword.get(opts, :filters, Map.get(query, :filters, %{}))
    queries = [view: view, date: Date.to_string(date)] ++ filter_query(filters)
    queries = if time = Keyword.get(opts, :time), do: queries ++ [time: time], else: queries

    case Keyword.get(opts, :action, :index) do
      :index -> ~p"/calendar?#{queries}"
      :new -> ~p"/calendar/new?#{queries}"
      {:show, id} -> ~p"/calendar/#{id}?#{queries}"
      {:edit, id} -> ~p"/calendar/#{id}/edit?#{queries}"
      :import -> ~p"/calendar/import?#{queries}"
      {:import, draft_id} -> ~p"/calendar/import/#{draft_id}?#{queries}"
      {:import, draft_id, event_id} -> ~p"/calendar/import/#{draft_id}/#{event_id}?#{queries}"
    end
  end

  # Calendar filters ride along in the URL so every link keeps them.
  defp filter_query(filters) do
    [
      type: Enum.join(Map.get(filters, :types, []), ","),
      status: Enum.join(Map.get(filters, :status, []), ","),
      host: if(Map.get(filters, :mine), do: "mine", else: Map.get(filters, :host) || "")
    ]
    |> Enum.reject(fn {_key, value} -> value == "" end)
  end
end
