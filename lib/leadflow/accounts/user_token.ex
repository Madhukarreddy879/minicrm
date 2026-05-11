defmodule LeadFlow.Accounts.UserToken do
  use Ecto.Schema
  import Ecto.Query

  @hash_algorithm :sha256
  @rand_size 32

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "user_tokens" do
    field :token, :binary, redact: true
    field :context, :string
    field :sent_to, :string
    field :last_used_at, :utc_datetime

    belongs_to :user, LeadFlow.Accounts.User
    belongs_to :organization, LeadFlow.Accounts.Organization

    timestamps(updated_at: false, type: :utc_datetime)
  end

  def build_session_token(user), do: build_token(user, "session")
  def build_api_token(user), do: build_token(user, "api")

  def verify_session_token_query(token),
    do: verify_token_query(token, "session", 60 * 60 * 24 * 14)

  def verify_api_token_query(token), do: verify_token_query(token, "api", 60 * 60 * 24 * 90)

  def token_and_context_query(token, context) do
    hashed_token = :crypto.hash(@hash_algorithm, token)
    from token in __MODULE__, where: token.token == ^hashed_token and token.context == ^context
  end

  defp build_token(user, context) do
    token = :crypto.strong_rand_bytes(@rand_size)

    {Base.url_encode64(token, padding: false),
     %__MODULE__{
       token: :crypto.hash(@hash_algorithm, token),
       context: context,
       sent_to: user.email,
       user_id: user.id,
       organization_id: user.organization_id
     }}
  end

  defp verify_token_query(encoded_token, context, max_age) do
    with {:ok, token} <- Base.url_decode64(encoded_token, padding: false) do
      hashed_token = :crypto.hash(@hash_algorithm, token)

      from token in __MODULE__,
        join: user in assoc(token, :user),
        join: org in assoc(token, :organization),
        where: token.token == ^hashed_token and token.context == ^context,
        where: token.inserted_at > ago(^max_age, "second"),
        where: user.active == true and org.active == true,
        preload: [user: [:organization]]
    else
      _ -> nil
    end
  end
end
