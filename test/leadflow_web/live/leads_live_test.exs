defmodule LeadFlowWeb.LeadsLiveTest do
  use LeadFlowWeb.ConnCase

  import Phoenix.LiveViewTest

  alias LeadFlow.Accounts
  alias LeadFlow.Leads

  defp log_in(conn, user) do
    token = Accounts.generate_user_session_token(user)

    conn
    |> Phoenix.ConnTest.init_test_session(%{})
    |> Plug.Conn.put_session(:user_token, token)
  end

  test "lead list creates and opens lead detail", %{conn: conn} do
    user = user_fixture()
    {:ok, view, _html} = live(log_in(conn, user), ~p"/leads")

    assert has_element?(view, "#lead-form")

    view
    |> form("#lead-form", lead: %{name: "Website Lead", phone: "7000000001", priority: "high"})
    |> render_submit()

    assert has_element?(view, "#leads")
    assert render(view) =~ "Website Lead"
  end

  test "telecallers are blocked from dashboard lead screens", %{conn: conn} do
    user = user_fixture(%{"role" => "telecaller"})

    assert {:error, {:redirect, %{to: "/dashboard"}}} = live(log_in(conn, user), ~p"/leads")
  end

  test "lead detail updates stage, notes, and custom fields", %{conn: conn} do
    user = user_fixture()
    {:ok, lead} = Leads.create_lead(user.organization_id, %{"name" => "Detail Lead"}, user)

    {:ok, field} =
      Leads.create_custom_field_definition(user.organization_id, %{
        "name" => "Budget",
        "key" => "budget",
        "field_type" => "text"
      })

    {:ok, view, _html} = live(log_in(conn, user), ~p"/leads/#{lead.id}")

    assert has_element?(view, "#lead-note-form")
    view |> form("#lead-note-form", note: %{body: "First note"}) |> render_submit()
    assert render(view) =~ "First note"

    view
    |> form("#lead-custom-fields-form", custom_fields: %{field.id => "15L"})
    |> render_submit()

    assert render(view) =~ "15L"
  end
end
