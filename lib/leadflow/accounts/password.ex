defmodule LeadFlow.Accounts.Password do
  @moduledoc false

  @iterations 160_000
  @salt_bytes 16
  @hash_bytes 32

  def hash(password) when is_binary(password) and byte_size(password) >= 8 do
    salt = :crypto.strong_rand_bytes(@salt_bytes)
    hash = derive(password, salt, @iterations)

    "pbkdf2_sha256$#{@iterations}$#{Base.url_encode64(salt, padding: false)}$#{Base.url_encode64(hash, padding: false)}"
  end

  def verify(password, "pbkdf2_sha256$" <> rest) when is_binary(password) do
    with [iterations, salt64, hash64] <- String.split(rest, "$"),
         {iterations, ""} <- Integer.parse(iterations),
         {:ok, salt} <- Base.url_decode64(salt64, padding: false),
         {:ok, expected} <- Base.url_decode64(hash64, padding: false) do
      candidate = derive(password, salt, iterations)
      Plug.Crypto.secure_compare(candidate, expected)
    else
      _ -> false
    end
  end

  def verify(_, _), do: false

  defp derive(password, salt, iterations) do
    :crypto.pbkdf2_hmac(:sha256, password, salt, iterations, @hash_bytes)
  end
end
