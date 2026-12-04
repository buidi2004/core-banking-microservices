defmodule RealtimeChatWeb.SupportController do
  use Phoenix.Controller, formats: [:json]

  alias RealtimeChat.Support

  def faq(conn, _params) do
    json_ok(conn, "FAQ list retrieved", Support.faqs())
  end

  def create_ticket(conn, params) do
    case require_user(conn) do
      {:error, err_conn} ->
        err_conn

      {:ok, user_id} ->
        subject = params["subject"] || "Yêu cầu hỗ trợ khách hàng"
        category = params["category"] || "GENERAL"
        initial_message = params["initialMessage"] || params["message"] || ""
        priority = params["priority"] || "NORMAL"

        case Support.create_ticket(user_id, subject, category, initial_message, priority) do
          {:ok, ticket} ->
            conn |> put_status(:created) |> json_ok("Support ticket created", ticket)

          {:error, reason} ->
            json_err(conn, 400, "BAD_REQUEST", inspect(reason))
        end
    end
  end

  def list_tickets(conn, _params) do
    with {:ok, user_id} <- require_user(conn),
         {:ok, tickets} <- Support.list_user_tickets(user_id) do
      json_ok(conn, "Tickets retrieved", tickets)
    else
      {:error, %Plug.Conn{} = err_conn} -> err_conn
    end
  end

  def admin_tickets(conn, _params) do
    with {:ok, _user_id} <- require_user(conn),
         :ok <- require_staff(conn),
         {:ok, tickets} <- Support.list_all_tickets() do
      json_ok(conn, "All tickets retrieved", tickets)
    else
      {:error, %Plug.Conn{} = err_conn} -> err_conn
    end
  end

  def ticket_detail(conn, %{"id" => id}) do
    with {:ok, user_id} <- require_user(conn) do
      case Support.get_ticket_detail(id) do
        {:ok, detail} ->
          if detail.ticket["userId"] != user_id and not staff_role?(conn) do
            json_err(conn, 403, "FORBIDDEN", "Only ticket owner or bank staff may view ticket")
          else
            json_ok(conn, "Ticket details retrieved", %{"ticket" => detail.ticket, "messages" => detail.messages})
          end

        {:error, :not_found} ->
          json_err(conn, 404, "NOT_FOUND", "Ticket not found: #{id}")
      end
    else
      {:error, %Plug.Conn{} = err_conn} -> err_conn
    end
  end

  def add_message(conn, %{"id" => id} = params) do
    with {:ok, user_id} <- require_user(conn) do
      case Support.get_ticket_detail(id) do
        {:error, :not_found} ->
          json_err(conn, 404, "NOT_FOUND", "Ticket not found: #{id}")

        {:ok, %{ticket: ticket}} ->
          if ticket["userId"] != user_id and not staff_role?(conn) do
            json_err(conn, 403, "FORBIDDEN", "Only ticket owner or bank staff may post to ticket")
          else
            content = params["content"] || ""
            sender_type = params["senderType"] || if(staff_role?(conn), do: "STAFF", else: "USER")

            case Support.add_message(id, user_id, sender_type, content) do
              {:ok, message} ->
                json_ok(conn, "Message sent to ticket thread", message)

              {:error, :not_found} ->
                json_err(conn, 404, "NOT_FOUND", "Ticket not found: #{id}")

              {:error, :ticket_closed} ->
                json_err(conn, 400, "TICKET_CLOSED", "Ticket đã đóng, không thể gửi thêm tin nhắn")

              {:error, :empty_message} ->
                json_err(conn, 400, "VALIDATION_ERROR", "Nội dung tin nhắn không được để trống")
            end
          end
      end
    else
      {:error, %Plug.Conn{} = err_conn} -> err_conn
    end
  end

  def resolve_ticket(conn, %{"id" => id} = params) do
    with {:ok, user_id} <- require_user(conn) do
      notes = params["resolutionNotes"] || "Đã giải quyết yêu cầu"

      case Support.get_ticket_detail(id) do
        {:error, :not_found} ->
          json_err(conn, 404, "NOT_FOUND", "Ticket not found: #{id}")

        {:ok, %{ticket: ticket}} ->
          if ticket["userId"] != user_id and not staff_role?(conn) do
            json_err(conn, 403, "FORBIDDEN", "Only ticket owner or bank staff may resolve ticket")
          else
            {:ok, updated} = Support.resolve_ticket(id, user_id, notes)
            json_ok(conn, "Ticket resolved successfully", updated)
          end
      end
    else
      {:error, %Plug.Conn{} = err_conn} -> err_conn
    end
  end

  def close_ticket(conn, %{"id" => id}) do
    with {:ok, user_id} <- require_user(conn) do
      case Support.get_ticket_detail(id) do
        {:error, :not_found} ->
          json_err(conn, 404, "NOT_FOUND", "Ticket not found: #{id}")

        {:ok, %{ticket: ticket}} ->
          if ticket["userId"] != user_id and not staff_role?(conn) do
            json_err(conn, 403, "FORBIDDEN", "Only ticket owner or bank staff may close ticket")
          else
            {:ok, updated} = Support.close_ticket(id, user_id)
            json_ok(conn, "Ticket closed successfully", updated)
          end
      end
    else
      {:error, %Plug.Conn{} = err_conn} -> err_conn
    end
  end

  def assign_agent(conn, %{"id" => id} = params) do
    with {:ok, user_id} <- require_user(conn),
         :ok <- require_staff(conn) do
      agent_id = params["agentId"] || user_id

      case Support.assign_agent(id, agent_id) do
        {:ok, updated} -> json_ok(conn, "Agent assigned to live chat ticket", updated)
        {:error, :not_found} -> json_err(conn, 404, "NOT_FOUND", "Ticket not found: #{id}")
      end
    else
      {:error, %Plug.Conn{} = err_conn} -> err_conn
    end
  end

  def handover(conn, params) do
    with {:ok, user_id} <- require_user(conn) do
      subject = params["subject"] || "Tư vấn trực tiếp với Chuyên viên CSKH"
      transcript = params["history"] || params["transcript"] || []

      case Support.handover_from_ai(user_id, subject, transcript) do
        {:ok, ticket} ->
          {:ok, detail} = Support.get_ticket_detail(ticket["id"])
          conn
          |> put_status(:created)
          |> json_ok("Live CSKH chat session created", %{"ticket" => detail.ticket, "messages" => detail.messages})

        {:error, reason} ->
          json_err(conn, 400, "BAD_REQUEST", inspect(reason))
      end
    else
      {:error, %Plug.Conn{} = err_conn} -> err_conn
    end
  end

  def presence(conn, _params) do
    json_ok(conn, "Realtime presence snapshot", Support.list_online_presence())
  end

  def internal_broadcast(conn, params) do
    with :ok <- require_internal_key(conn) do
      topic = params["topic"] || "/topic/admin/notifications"
      payload = params["payload"] || %{}
      Support.broadcast_stomp(topic, payload)
      json_ok(conn, "Realtime broadcast delivered", %{"topic" => topic, "delivered" => true})
    else
      {:error, %Plug.Conn{} = err_conn} -> err_conn
    end
  end

  defp require_user(conn) do
    user_id = Plug.Conn.get_req_header(conn, "x-user-id") |> List.first() |> to_string() |> String.trim()

    if user_id == "" do
      {:error, conn |> json_err(401, "UNAUTHORIZED", "Missing trusted header X-User-Id") |> halt()}
    else
      {:ok, user_id}
    end
  end

  defp require_staff(conn) do
    if staff_role?(conn) do
      :ok
    else
      {:error,
       conn
       |> json_err(403, "FORBIDDEN", "Only Bank Staff (Teller, Manager, Admin) may access admin tickets")
       |> halt()}
    end
  end

  defp staff_role?(conn) do
    r1 = Plug.Conn.get_req_header(conn, "x-user-role") |> List.first() |> to_string()
    r2 = Plug.Conn.get_req_header(conn, "x-user-roles") |> List.first() |> to_string()
    combined = String.upcase("#{r1},#{r2}")
    Enum.any?(["TELLER", "MANAGER", "ADMIN", "SUPPORT", "STAFF"], &String.contains?(combined, &1))
  end

  defp require_internal_key(conn) do
    expected = Application.get_env(:realtime_chat, :internal_api_key, "")
    provided = Plug.Conn.get_req_header(conn, "x-internal-key") |> List.first() |> to_string()

    if expected != "" and byte_size(expected) == byte_size(provided) and Plug.Crypto.secure_compare(expected, provided) do
      :ok
    else
      {:error, conn |> json_err(401, "UNAUTHORIZED", "Invalid X-Internal-Key") |> halt()}
    end
  end

  defp json_ok(conn, message, data) do
    json(conn, %{success: true, message: message, data: data, errorCode: nil})
  end

  defp json_err(conn, status, code, message) do
    conn
    |> put_status(status)
    |> json(%{success: false, message: message, data: nil, errorCode: code})
  end
end
