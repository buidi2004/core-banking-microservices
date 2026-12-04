defmodule RealtimeChat.ChatDomainTest do
  use ExUnit.Case, async: false

  alias RealtimeChat.Support
  alias RealtimeChat.Store.Memory

  setup do
    Memory.reset!()
    :ok
  end

  test "creates ticket, transitions OPEN -> IN_PROGRESS -> RESOLVED -> CLOSED, and rejects post on CLOSED" do
    {:ok, ticket} = Support.create_ticket("user-1", "Chuyển tiền bị treo", "TRANSACTION", "Em chuyển 2 triệu chưa thấy nhận")
    assert ticket["status"] == "OPEN"
    assert ticket["userId"] == "user-1"
    assert ticket["category"] == "TRANSACTION"

    {:ok, staff_msg} = Support.add_message(ticket["id"], "teller-1", "STAFF", "Chào bạn, mình đang kiểm tra mã GD ạ.")
    assert staff_msg["senderType"] == "STAFF"

    {:ok, detail} = Support.get_ticket_detail(ticket["id"])
    assert detail.ticket["status"] == "IN_PROGRESS"
    assert length(detail.messages) == 2

    {:ok, resolved} = Support.resolve_ticket(ticket["id"], "teller-1", "Đã đối soát xong")
    assert resolved["status"] == "RESOLVED"

    {:ok, closed} = Support.close_ticket(ticket["id"], "teller-1")
    assert closed["status"] == "CLOSED"

    assert {:error, :ticket_closed} = Support.add_message(ticket["id"], "user-1", "USER", "Alo?")
  end

  test "handover from AI chatbot preserves transcript and creates live CSKH room" do
    {:ok, room} =
      Support.handover_from_ai("user-2", "Hỗ trợ khóa thẻ khẩn cấp", [
        %{"role" => "user", "content" => "Tôi bị mất thẻ Visa"},
        %{"role" => "assistant", "content" => "Đang chuyển tiếp chuyên viên CSKH"}
      ])

    assert room["status"] == "OPEN"
    assert room["category"] == "LIVE_CHAT"
    {:ok, detail} = Support.get_ticket_detail(room["id"])
    assert length(detail.messages) >= 2
  end
end
