defmodule LeadFlow.Tenants.Scope do
  @moduledoc "Tenant scope passed from LiveView/API boundaries into context calls."

  alias LeadFlow.Accounts.User

  defstruct [:organization_id, :user_id, :role]

  def from_user(%User{} = user) do
    %__MODULE__{organization_id: user.organization_id, user_id: user.id, role: user.role}
  end

  def can_manage_users?(%__MODULE__{role: role}), do: role in ["owner", "admin", "manager"]
  def can_manage_users?(_), do: false
end
