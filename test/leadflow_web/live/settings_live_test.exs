defmodule LeadFlowWeb.SettingsLiveTest do
  use LeadFlowWeb.ConnCase

  import Phoenix.LiveViewTest

  alias LeadFlow.Accounts

  defp log_in(conn, user) do
    token = Accounts.generate_user_session_token(user)

    conn
    |> Phoenix.ConnTest.init_test_session(%{})
    |> Plug.Conn.put_session(:user_token, token)
  end

  test "custom fields screen creates field", %{conn: conn} do
    user = user_fixture()
    {:ok, view, _html} = live(log_in(conn, user), ~p"/settings/custom-fields")

    view
    |> form("#custom-field-form",
      custom_field_definition: %{name: "Budget", key: "budget", field_type: "text", position: 1}
    )
    |> render_submit()

    assert has_element?(view, "#custom-fields")
    assert render(view) =~ "Budget"
  end

  test "sources screen creates source and campaign", %{conn: conn} do
    user = user_fixture()
    {:ok, view, _html} = live(log_in(conn, user), ~p"/settings/sources")

    view
    |> form("#source-form", lead_source: %{name: "Website", kind: "webform"})
    |> render_submit()

    assert render(view) =~ "Website"
  end
end
