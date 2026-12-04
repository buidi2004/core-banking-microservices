defmodule RealtimeChatWeb.SocketsTest do
  use ExUnit.Case, async: false

  alias RealtimeChat.Store.Memory
  alias RealtimeChat.Support
  alias RealtimeChatWeb.{LiveChatSocket, StompSocket}

  setup do
    Memory.reset!()
    :ok
  end

  test "StompSocket handles CONNECT, SUBSCRIBE, and receives PubSub broadcast" do
    {:ok, state} = StompSocket.init(user_id: "u-stomp")
    connect_frame = "CONNECT\naccept-version:1.2\n\n\0"
    {:push, {:text, connected}, state} = StompSocket.handle_in({connect_frame, [opcode: :text]}, state)
    assert String.starts_with?(connected, "CONNECTED\n")

    sub_frame = "SUBSCRIBE\nid:sub-7\ndestination:/topic/wallets/w-7/notifications\n\n\0"
    {:ok, state} = StompSocket.handle_in({sub_frame, [opcode: :text]}, state)

    {:push, [{:text, msg_frame}], _state} =
      StompSocket.handle_info({:stomp_broadcast, "/topic/wallets/w-7/notifications", %{"amount" => 250_000}}, state)

    assert String.contains?(msg_frame, "subscription:sub-7")
    assert String.contains?(msg_frame, "250000")
  end

  test "LiveChatSocket joins room, persists message, and broadcasts to peer" do
    {:ok, ticket} = Support.create_ticket("cust-ws", "WS Live Chat", "LIVE_CHAT", "Hi")
    tid = ticket["id"]

    {:ok, cust_state} = LiveChatSocket.init(user_id: "cust-ws", role: "ROLE_USER")
    join_payload = Jason.encode!(%{"type" => "join", "ticketId" => tid, "userId" => "cust-ws", "role" => "ROLE_USER"})
    {:push, {:text, joined_json}, cust_state} = LiveChatSocket.handle_in({join_payload, [opcode: :text]}, cust_state)
    assert Jason.decode!(joined_json)["type"] == "joined"

    msg_payload = Jason.encode!(%{"type" => "message", "ticketId" => tid, "content" => "Em cần hỗ trợ chuyển khoản"})
    {:push, {:text, ack_json}, _cust_state} = LiveChatSocket.handle_in({msg_payload, [opcode: :text]}, cust_state)
    assert Jason.decode!(ack_json)["type"] == "message:ack"

    assert_receive {:chat_message, ^tid, %{"content" => "Em cần hỗ trợ chuyển khoản"}}, 500
  end
end
