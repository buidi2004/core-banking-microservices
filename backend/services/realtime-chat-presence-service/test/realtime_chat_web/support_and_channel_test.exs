defmodule RealtimeChatWeb.SupportAndChannelTest do
  use ExUnit.Case, async: false
  import Plug.Conn, only: [put_req_header: 3]
  import Phoenix.ConnTest
  import Phoenix.ChannelTest

  @endpoint RealtimeChatWeb.Endpoint

  alias RealtimeChat.Store.Memory

  setup do
    Memory.reset!()
    :ok
  end

  test "REST endpoints enforce user/staff auth and support full live chat ticket lifecycle" do
    conn = build_conn() |> get("/healthz")
    assert json_response(conn, 200)["data"]["language"] == "elixir"

    unauth = build_conn() |> get("/api/v1/support/tickets")
    assert unauth.status == 401

    forbidden =
      build_conn()
      |> put_req_header("x-user-id", "u-1")
      |> put_req_header("x-user-role", "ROLE_USER")
      |> get("/api/v1/support/admin/tickets")

    assert forbidden.status == 403

    created =
      build_conn()
      |> put_req_header("x-user-id", "u-1")
      |> post("/api/v1/support/tickets?subject=Can+ho+tro&category=GENERAL&initialMessage=Xin+chao")

    assert created.status == 201
    ticket_id = json_response(created, 201)["data"]["id"]

    reply =
      build_conn()
      |> put_req_header("x-user-id", "staff-1")
      |> put_req_header("x-user-role", "ROLE_TELLER")
      |> post("/api/v1/support/tickets/#{ticket_id}/messages?content=Da+tiep+nhan&senderType=STAFF")

    assert reply.status == 200
    assert json_response(reply, 200)["data"]["senderType"] == "STAFF"

    admin_list =
      build_conn()
      |> put_req_header("x-user-id", "staff-1")
      |> put_req_header("x-user-role", "ROLE_TELLER")
      |> get("/api/v1/support/admin/tickets")

    assert admin_list.status == 200
    assert Enum.any?(json_response(admin_list, 200)["data"], &(&1["id"] == ticket_id))

    # IDOR defense: unrelated user cannot read or post to u-1's ticket
    other_detail =
      build_conn()
      |> put_req_header("x-user-id", "u-attacker")
      |> put_req_header("x-user-role", "ROLE_USER")
      |> get("/api/v1/support/tickets/#{ticket_id}")
    assert other_detail.status == 403

    other_msg =
      build_conn()
      |> put_req_header("x-user-id", "u-attacker")
      |> put_req_header("x-user-role", "ROLE_USER")
      |> post("/api/v1/support/tickets/#{ticket_id}/messages?content=Hijack")
    assert other_msg.status == 403
  end

  test "internal broadcast enforces X-Internal-Key and pushes to Phoenix PubSub" do
    unauth =
      build_conn()
      |> put_req_header("content-type", "application/json")
      |> post("/internal/v1/realtime/broadcast", Jason.encode!(%{topic: "/topic/admin/notifications", payload: %{ok: true}}))

    assert unauth.status == 401

    Phoenix.PubSub.subscribe(RealtimeChat.PubSub, "stomp:/topic/admin/notifications")

    ok_conn =
      build_conn()
      |> put_req_header("content-type", "application/json")
      |> put_req_header("x-internal-key", "test-internal-key")
      |> post("/internal/v1/realtime/broadcast", Jason.encode!(%{topic: "/topic/admin/notifications", payload: %{type: "DEPOSIT", amount: 100_000}}))

    assert ok_conn.status == 200
    assert_receive {:stomp_broadcast, "/topic/admin/notifications", %{"type" => "DEPOSIT", "amount" => 100_000}}, 500
  end

  test "Phoenix SupportChannel streams two-way messages and tracks Phoenix Presence" do
    {:ok, ticket} = RealtimeChat.Support.create_ticket("cust-99", "Live Chat Test", "LIVE_CHAT", "Hello agent")
    ticket_id = ticket["id"]

    {:ok, socket_cust} = Phoenix.ChannelTest.connect(RealtimeChatWeb.UserSocket, %{"user_id" => "cust-99", "role" => "ROLE_USER"})
    {:ok, _, channel_cust} = subscribe_and_join(socket_cust, "support:ticket:#{ticket_id}", %{})

    assert_push "presence_state", %{"cust-99" => _}

    {:ok, socket_staff} = Phoenix.ChannelTest.connect(RealtimeChatWeb.UserSocket, %{"user_id" => "teller-99", "role" => "ROLE_TELLER"})
    {:ok, _, _channel_staff} = subscribe_and_join(socket_staff, "support:ticket:#{ticket_id}", %{})

    ref = push(channel_cust, "message:new", %{"content" => "Em cần hỗ trợ ngay ạ"})
    assert_reply ref, :ok, %{"content" => "Em cần hỗ trợ ngay ạ"}
    assert_broadcast "message:new", %{"content" => "Em cần hỗ trợ ngay ạ", "senderType" => "USER"}

    push(channel_cust, "typing:update", %{"typing" => true})
    assert_broadcast "typing:update", %{"userId" => "cust-99", "typing" => true}

    {:ok, socket_other} = Phoenix.ChannelTest.connect(RealtimeChatWeb.UserSocket, %{"user_id" => "intruder-1", "role" => "ROLE_USER"})
    assert {:error, %{reason: "forbidden"}} = subscribe_and_join(socket_other, "support:ticket:#{ticket_id}", %{})
  end
end
