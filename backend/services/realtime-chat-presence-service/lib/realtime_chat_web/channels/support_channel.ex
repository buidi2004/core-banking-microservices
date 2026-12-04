defmodule RealtimeChatWeb.SupportChannel do
  use Phoenix.Channel

  alias RealtimeChat.Support
  alias RealtimeChatWeb.Presence

  @impl true
  def join("support:ticket:" <> ticket_id, _payload, socket) do
    user_id = socket.assigns[:user_id]
    role = String.upcase(to_string(socket.assigns[:role] || ""))
    is_staff = Enum.any?(["TELLER", "MANAGER", "ADMIN", "STAFF", "SUPPORT"], &String.contains?(role, &1))

    case Support.get_ticket_detail(ticket_id) do
      {:ok, %{ticket: ticket}} when is_map(ticket) ->
        if ticket["userId"] == user_id or is_staff do
          send(self(), :after_join)
          {:ok, assign(socket, :ticket_id, ticket_id)}
        else
          {:error, %{reason: "forbidden"}}
        end

      _ ->
        {:error, %{reason: "not_found"}}
    end
  end

  def join("support:lobby", _payload, socket) do
    send(self(), :after_join)
    {:ok, assign(socket, :ticket_id, "lobby")}
  end

  @impl true
  def handle_info(:after_join, socket) do
    {:ok, _} =
      Presence.track(socket, socket.assigns.user_id, %{
        online_at: System.system_time(:second),
        role: socket.assigns.role,
        ticket_id: socket.assigns.ticket_id
      })

    push(socket, "presence_state", Presence.list(socket))
    {:noreply, socket}
  end

  @impl true
  def handle_in("message:new", %{"content" => content} = payload, socket) do
    ticket_id = socket.assigns.ticket_id
    user_id = socket.assigns.user_id
    role = socket.assigns.role || ""

    sender_type =
      payload["senderType"] ||
        if String.contains?(String.upcase(role), ["TELLER", "MANAGER", "ADMIN", "STAFF", "SUPPORT"]),
          do: "STAFF",
          else: "USER"

    case Support.add_message(ticket_id, user_id, sender_type, content) do
      {:ok, msg} ->
        {:reply, {:ok, msg}, socket}

      {:error, reason} ->
        {:reply, {:error, %{reason: to_string(reason)}}, socket}
    end
  end

  def handle_in("typing:update", %{"typing" => typing}, socket) do
    Support.broadcast_typing(socket.assigns.ticket_id, socket.assigns.user_id, socket.assigns.role, typing)
    {:noreply, socket}
  end
end
