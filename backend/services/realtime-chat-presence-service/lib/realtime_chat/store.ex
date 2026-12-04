defmodule RealtimeChat.Store do
  @moduledoc """
  Persistence port for support tickets & live chat message threads.
  """

  @callback create_ticket(map()) :: {:ok, map()} | {:error, term()}
  @callback get_ticket(String.t()) :: {:ok, map()} | {:error, :not_found | term()}
  @callback list_user_tickets(String.t()) :: {:ok, [map()]} | {:error, term()}
  @callback list_all_tickets() :: {:ok, [map()]} | {:error, term()}
  @callback add_message(String.t(), map()) :: {:ok, map()} | {:error, :not_found | :ticket_closed | term()}
  @callback list_messages(String.t()) :: {:ok, [map()]} | {:error, :not_found | term()}
  @callback resolve_ticket(String.t(), String.t(), String.t()) :: {:ok, map()} | {:error, :not_found | term()}
  @callback close_ticket(String.t(), String.t()) :: {:ok, map()} | {:error, :not_found | term()}
  @callback assign_agent(String.t(), String.t()) :: {:ok, map()} | {:error, :not_found | term()}
end
