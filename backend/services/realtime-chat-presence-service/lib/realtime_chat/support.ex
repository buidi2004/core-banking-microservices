defmodule RealtimeChat.Support do
  @moduledoc """
  Core Live Chat & Support Ticket service backed by Phoenix.PubSub + Store.
  """

  alias RealtimeChat.PresenceRegistry

  def store do
    Application.get_env(:realtime_chat, :store_module, RealtimeChat.Store.Postgres)
  end

  def create_ticket(user_id, subject, category, initial_message, priority \\ "NORMAL") do
    attrs = %{
      "userId" => user_id,
      "subject" => subject,
      "description" => initial_message || "",
      "category" => if(is_binary(category) and String.trim(category) != "", do: category, else: "GENERAL"),
      "priority" => priority,
      "initialMessage" => initial_message || ""
    }

    with {:ok, ticket} <- store().create_ticket(attrs) do
      broadcast_ticket_event(ticket["id"], "ticket:created", ticket)
      broadcast_stomp("/topic/admin/notifications", %{
        "type" => "SUPPORT_TICKET_CREATED",
        "ticketId" => ticket["id"],
        "userId" => user_id,
        "title" => "Yêu cầu hỗ trợ mới: #{ticket["subject"]}",
        "body" => initial_message || ticket["subject"],
        "timestamp" => ticket["createdAt"]
      })

      {:ok, ticket}
    end
  end

  def handover_from_ai(user_id, subject, transcript_messages) when is_list(transcript_messages) do
    mapped =
      transcript_messages
      |> Enum.map(fn m ->
        role = to_string(m["role"] || m[:role] || "user") |> String.downcase()
        content = to_string(m["content"] || m[:content] || "")
        sender_type = if role == "user", do: "USER", else: "AI_BOT"
        %{"senderId" => if(role == "user", do: user_id, else: "senhong-ai"), "senderType" => sender_type, "content" => content}
      end)
      |> Enum.reject(&(String.trim(&1["content"]) == ""))

    attrs = %{
      "userId" => user_id,
      "subject" => if(is_binary(subject) and String.trim(subject) != "", do: subject, else: "Tư vấn trực tiếp với Chuyên viên CSKH"),
      "description" => "Chuyển tiếp hội thoại từ Trợ lý AI Sen Hồng sang chuyên viên CSKH",
      "category" => "LIVE_CHAT",
      "priority" => "HIGH",
      "initialMessages" => mapped
    }

    with {:ok, ticket} <- store().create_ticket(attrs) do
      broadcast_ticket_event(ticket["id"], "ticket:created", ticket)
      broadcast_stomp("/topic/admin/notifications", %{
        "type" => "LIVE_CHAT_HANDOVER",
        "ticketId" => ticket["id"],
        "userId" => user_id,
        "title" => "Khách hàng yêu cầu gặp Chuyên viên CSKH",
        "body" => ticket["subject"],
        "timestamp" => ticket["createdAt"]
      })

      {:ok, ticket}
    end
  end

  def get_ticket_detail(ticket_id) do
    with {:ok, ticket} <- store().get_ticket(ticket_id),
         {:ok, messages} <- store().list_messages(ticket_id) do
      {:ok, %{ticket: ticket, messages: messages}}
    end
  end

  def list_user_tickets(user_id), do: store().list_user_tickets(user_id)
  def list_all_tickets, do: store().list_all_tickets()
  def list_messages(ticket_id), do: store().list_messages(ticket_id)

  def add_message(ticket_id, sender_id, sender_type, content) do
    clean = String.trim(to_string(content || ""))

    if clean == "" do
      {:error, :empty_message}
    else
      with {:ok, msg} <-
             store().add_message(ticket_id, %{
               "senderId" => sender_id,
               "senderType" => normalize_sender_type(sender_type),
               "content" => clean
             }) do
        broadcast_chat_message(ticket_id, msg)
        {:ok, msg}
      end
    end
  end

  def resolve_ticket(ticket_id, staff_id, notes) do
    with {:ok, ticket} <- store().resolve_ticket(ticket_id, staff_id, notes) do
      broadcast_ticket_event(ticket_id, "ticket:resolved", ticket)
      {:ok, ticket}
    end
  end

  def close_ticket(ticket_id, staff_id) do
    with {:ok, ticket} <- store().close_ticket(ticket_id, staff_id) do
      broadcast_ticket_event(ticket_id, "ticket:closed", ticket)
      {:ok, ticket}
    end
  end

  def assign_agent(ticket_id, agent_id) do
    with {:ok, ticket} <- store().assign_agent(ticket_id, agent_id) do
      broadcast_ticket_event(ticket_id, "ticket:assigned", ticket)
      {:ok, ticket}
    end
  end

  def broadcast_stomp(destination, payload) when is_binary(destination) do
    Phoenix.PubSub.broadcast(RealtimeChat.PubSub, "stomp:" <> destination, {:stomp_broadcast, destination, payload})
  end

  def broadcast_chat_message(ticket_id, msg) do
    Phoenix.PubSub.broadcast(RealtimeChat.PubSub, "chat:ticket:" <> ticket_id, {:chat_message, ticket_id, msg})
    Phoenix.PubSub.broadcast(RealtimeChat.PubSub, "chat:staff", {:chat_message, ticket_id, msg})
    RealtimeChatWeb.Endpoint.broadcast("support:ticket:" <> ticket_id, "message:new", msg)

    broadcast_stomp("/topic/support/tickets/" <> ticket_id, msg)
    broadcast_stomp("/topic/admin/notifications", %{
      "type" => "LIVE_CHAT_MESSAGE",
      "ticketId" => ticket_id,
      "senderType" => msg["senderType"],
      "title" => "Tin nhắn CSKH mới",
      "body" => msg["content"],
      "timestamp" => msg["sentAt"]
    })
  end

  def broadcast_typing(ticket_id, user_id, role, typing) do
    event = %{"ticketId" => ticket_id, "userId" => user_id, "role" => role, "typing" => !!typing}
    Phoenix.PubSub.broadcast(RealtimeChat.PubSub, "chat:ticket:" <> ticket_id, {:chat_typing, ticket_id, event})
    RealtimeChatWeb.Endpoint.broadcast("support:ticket:" <> ticket_id, "typing:update", event)
  end

  def broadcast_ticket_event(ticket_id, event_name, ticket) do
    Phoenix.PubSub.broadcast(RealtimeChat.PubSub, "chat:ticket:" <> ticket_id, {:ticket_event, event_name, ticket})
    Phoenix.PubSub.broadcast(RealtimeChat.PubSub, "chat:staff", {:ticket_event, event_name, ticket})
    RealtimeChatWeb.Endpoint.broadcast("support:ticket:" <> ticket_id, event_name, ticket)
  end

  def list_online_presence do
    PresenceRegistry.list_all()
  end

  def faqs do
    [
      %{
        "question" => "Làm sao để nạp tiền vào ví?",
        "answer" => "Bạn có thể nạp tiền thông qua Ngân hàng đã liên kết, quầy giao dịch hoặc mã VietQR."
      },
      %{
        "question" => "Hạn mức giao dịch và quy định QĐ 2345/QĐ-NHNN là gì?",
        "answer" => "Giao dịch trên 10 triệu VND/lần hoặc tổng trên 20 triệu VND/ngày cần xác thực sinh trắc học khuôn mặt; trên 500 triệu cần ký số PKI/Smart OTP."
      },
      %{
        "question" => "Làm sao kết nối trực tiếp với Chuyên viên CSKH?",
        "answer" => "Bạn có thể nhấn nút 'Gặp chuyên viên CSKH' ngay trong khung Trò chuyện trực tuyến để mở phiên chat 2 chiều thời gian thực."
      }
    ]
  end

  defp normalize_sender_type(nil), do: "USER"
  defp normalize_sender_type(""), do: "USER"
  defp normalize_sender_type(s), do: s |> to_string() |> String.trim() |> String.upcase()
end
