defmodule RealtimeChatWeb.LiveChatSocket do
  @moduledoc """
  Lightweight JSON WebSocket endpoint (/ws-chat) for native Flutter & React Live Chat.
  Supports 2-way customer <-> CSKH messaging, typing indicators, staff ticket stream,
  and online presence backed by Phoenix.PubSub.
  """
  @behaviour WebSock

  alias RealtimeChat.PresenceRegistry
  alias RealtimeChat.Support

  @impl true
  def init(opts) do
    state = %{
      user_id: opts[:user_id] || "guest",
      role: opts[:role] || "ROLE_USER",
      rooms: MapSet.new(),
      staff_subscribed: false
    }

    PresenceRegistry.register(self(), %{
      "transport" => "LIVE_CHAT_WS",
      "userId" => state.user_id,
      "role" => state.role,
      "connectedAt" => DateTime.utc_now() |> DateTime.to_iso8601()
    })

    {:ok, state}
  end

  @impl true
  def handle_in({text, [opcode: :text]}, state) do
    case Jason.decode(text) do
      {:ok, %{"type" => "ping"}} ->
        {:push, {:text, Jason.encode!(%{"type" => "pong", "ts" => System.system_time(:millisecond)})}, state}

      {:ok, %{"type" => "auth"} = msg} ->
        user_id = to_string(msg["userId"] || state.user_id)
        role = to_string(msg["role"] || state.role)

        PresenceRegistry.register(self(), %{
          "transport" => "LIVE_CHAT_WS",
          "userId" => user_id,
          "role" => role,
          "connectedAt" => DateTime.utc_now() |> DateTime.to_iso8601()
        })

        state = %{state | user_id: user_id, role: role}

        state =
          if staff?(role) and not state.staff_subscribed do
            Phoenix.PubSub.subscribe(RealtimeChat.PubSub, "chat:staff")
            %{state | staff_subscribed: true}
          else
            state
          end

        {:push, {:text, Jason.encode!(%{"type" => "auth:ok", "userId" => user_id, "role" => role, "online" => Support.list_online_presence()})}, state}

      {:ok, %{"type" => "join", "ticketId" => ticket_id} = msg} ->
        user_id = to_string(msg["userId"] || state.user_id)
        role = to_string(msg["role"] || state.role)
        topic = "chat:ticket:" <> to_string(ticket_id)
        Phoenix.PubSub.subscribe(RealtimeChat.PubSub, topic)

        state = %{state | user_id: user_id, role: role, rooms: MapSet.put(state.rooms, to_string(ticket_id))}

        PresenceRegistry.register(self(), %{
          "transport" => "LIVE_CHAT_WS",
          "userId" => user_id,
          "role" => role,
          "ticketId" => to_string(ticket_id),
          "connectedAt" => DateTime.utc_now() |> DateTime.to_iso8601()
        })

        {:push, {:text, Jason.encode!(%{"type" => "joined", "ticketId" => ticket_id, "online" => Support.list_online_presence()})}, state}

      {:ok, %{"type" => "message", "ticketId" => ticket_id, "content" => content} = msg} ->
        sender_id = to_string(msg["userId"] || state.user_id)
        role = to_string(msg["role"] || state.role)
        sender_type = msg["senderType"] || if(staff?(role), do: "STAFF", else: "USER")

        case Support.add_message(to_string(ticket_id), sender_id, sender_type, content) do
          {:ok, saved} ->
            {:push, {:text, Jason.encode!(%{"type" => "message:ack", "ticketId" => ticket_id, "data" => saved})}, state}

          {:error, reason} ->
            {:push, {:text, Jason.encode!(%{"type" => "error", "message" => to_string(reason)})}, state}
        end

      {:ok, %{"type" => "typing", "ticketId" => ticket_id, "typing" => typing}} ->
        Support.broadcast_typing(to_string(ticket_id), state.user_id, state.role, typing)
        {:ok, state}

      _ ->
        {:ok, state}
    end
  end

  def handle_in(_, state), do: {:ok, state}

  @impl true
  def handle_info({:chat_message, ticket_id, msg}, state) do
    frame = Jason.encode!(%{"type" => "message:new", "ticketId" => ticket_id, "data" => msg})
    {:push, {:text, frame}, state}
  end

  def handle_info({:chat_typing, ticket_id, event}, state) do
    frame = Jason.encode!(%{"type" => "typing:update", "ticketId" => ticket_id, "data" => event})
    {:push, {:text, frame}, state}
  end

  def handle_info({:ticket_event, event_name, ticket}, state) do
    frame = Jason.encode!(%{"type" => event_name, "ticketId" => ticket["id"], "data" => ticket})
    {:push, {:text, frame}, state}
  end

  def handle_info(_, state), do: {:ok, state}

  @impl true
  def terminate(_reason, _state) do
    PresenceRegistry.unregister(self())
    :ok
  end

  defp staff?(role) do
    upper = String.upcase(to_string(role || ""))
    Enum.any?(["TELLER", "MANAGER", "ADMIN", "SUPPORT", "STAFF"], &String.contains?(upper, &1))
  end
end
