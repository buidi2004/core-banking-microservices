defmodule RealtimeChat.Store.Postgres do
  @moduledoc """
  PostgreSQL-backed store (ewallet_realtime_db) using Postgrex.
  Automatically initializes schema idempotently at startup.
  """
  use GenServer
  @behaviour RealtimeChat.Store

  require Logger

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    conn_opts = [
      hostname: Keyword.fetch!(opts, :hostname),
      port: Keyword.fetch!(opts, :port),
      database: Keyword.fetch!(opts, :database),
      username: Keyword.fetch!(opts, :username),
      password: Keyword.fetch!(opts, :password)
    ]

    {:ok, conn} = Postgrex.start_link(conn_opts)
    ensure_schema!(conn)
    {:ok, %{conn: conn}}
  end

  defp ensure_schema!(conn) do
    Postgrex.query!(
      conn,
      """
      CREATE TABLE IF NOT EXISTS support_tickets (
          id VARCHAR(36) PRIMARY KEY,
          user_id VARCHAR(64) NOT NULL,
          subject VARCHAR(255) NOT NULL,
          description TEXT NOT NULL DEFAULT '',
          category VARCHAR(50) NOT NULL DEFAULT 'GENERAL',
          status VARCHAR(24) NOT NULL DEFAULT 'OPEN',
          priority VARCHAR(24) NOT NULL DEFAULT 'NORMAL',
          assigned_agent_id VARCHAR(64),
          resolved_at TIMESTAMPTZ,
          resolved_by VARCHAR(64),
          created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
          updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
      """,
      []
    )

    Postgrex.query!(
      conn,
      "CREATE INDEX IF NOT EXISTS idx_rt_tickets_user ON support_tickets(user_id, created_at DESC);",
      []
    )

    Postgrex.query!(
      conn,
      "CREATE INDEX IF NOT EXISTS idx_rt_tickets_status ON support_tickets(status, created_at DESC);",
      []
    )

    Postgrex.query!(
      conn,
      """
      CREATE TABLE IF NOT EXISTS live_chat_messages (
          id VARCHAR(36) PRIMARY KEY,
          ticket_id VARCHAR(36) NOT NULL REFERENCES support_tickets(id) ON DELETE CASCADE,
          sender_id VARCHAR(64) NOT NULL,
          sender_type VARCHAR(24) NOT NULL,
          content TEXT NOT NULL,
          sent_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
      """,
      []
    )

    Postgrex.query!(
      conn,
      "CREATE INDEX IF NOT EXISTS idx_rt_messages_ticket ON live_chat_messages(ticket_id, sent_at ASC);",
      []
    )
  end

  @impl true
  def create_ticket(attrs), do: GenServer.call(__MODULE__, {:create_ticket, attrs})

  @impl true
  def get_ticket(id), do: GenServer.call(__MODULE__, {:get_ticket, id})

  @impl true
  def list_user_tickets(user_id), do: GenServer.call(__MODULE__, {:list_user_tickets, user_id})

  @impl true
  def list_all_tickets, do: GenServer.call(__MODULE__, :list_all_tickets)

  @impl true
  def add_message(ticket_id, msg_attrs), do: GenServer.call(__MODULE__, {:add_message, ticket_id, msg_attrs})

  @impl true
  def list_messages(ticket_id), do: GenServer.call(__MODULE__, {:list_messages, ticket_id})

  @impl true
  def resolve_ticket(ticket_id, staff_id, notes),
    do: GenServer.call(__MODULE__, {:resolve_ticket, ticket_id, staff_id, notes})

  @impl true
  def close_ticket(ticket_id, staff_id), do: GenServer.call(__MODULE__, {:close_ticket, ticket_id, staff_id})

  @impl true
  def assign_agent(ticket_id, agent_id), do: GenServer.call(__MODULE__, {:assign_agent, ticket_id, agent_id})

  @impl true
  def handle_call({:create_ticket, attrs}, _from, %{conn: conn} = state) do
    id = attrs["id"] || EctoLikeUuid.generate()
    now = DateTime.utc_now()

    case Postgrex.query(
           conn,
           """
           INSERT INTO support_tickets (id, user_id, subject, description, category, status, priority, assigned_agent_id, created_at, updated_at)
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $9)
           """,
           [
             id,
             attrs["userId"],
             attrs["subject"],
             attrs["description"] || "",
             attrs["category"] || "GENERAL",
             attrs["status"] || "OPEN",
             attrs["priority"] || "NORMAL",
             attrs["assignedAgentId"],
             now
           ]
         ) do
      {:ok, _} ->
        initial_messages =
          case attrs["initialMessages"] do
            list when is_list(list) -> list
            _ ->
              initial = attrs["initialMessage"] || ""
              if initial != "", do: [%{"senderId" => attrs["userId"], "senderType" => "USER", "content" => initial}], else: []
          end

        Enum.each(initial_messages, fn m ->
          msg_id = m["id"] || EctoLikeUuid.generate()
          sent_at = DateTime.utc_now()

          Postgrex.query(
            conn,
            """
            INSERT INTO live_chat_messages (id, ticket_id, sender_id, sender_type, content, sent_at)
            VALUES ($1, $2, $3, $4, $5, $6)
            """,
            [msg_id, id, m["senderId"] || "SYSTEM", m["senderType"] || "USER", m["content"] || "", sent_at]
          )
        end)

        {:reply, fetch_ticket(conn, id), state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call({:get_ticket, id}, _from, %{conn: conn} = state) do
    {:reply, fetch_ticket(conn, id), state}
  end

  def handle_call({:list_user_tickets, user_id}, _from, %{conn: conn} = state) do
    case Postgrex.query(
           conn,
           """
           SELECT id, user_id, subject, description, category, status, priority, assigned_agent_id, resolved_at, resolved_by, created_at, updated_at
           FROM support_tickets WHERE user_id = $1 ORDER BY created_at DESC
           """,
           [user_id]
         ) do
      {:ok, res} -> {:reply, {:ok, Enum.map(res.rows, &row_to_ticket/1)}, state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  def handle_call(:list_all_tickets, _from, %{conn: conn} = state) do
    case Postgrex.query(
           conn,
           """
           SELECT id, user_id, subject, description, category, status, priority, assigned_agent_id, resolved_at, resolved_by, created_at, updated_at
           FROM support_tickets ORDER BY created_at DESC
           """,
           []
         ) do
      {:ok, res} -> {:reply, {:ok, Enum.map(res.rows, &row_to_ticket/1)}, state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  def handle_call({:add_message, ticket_id, attrs}, _from, %{conn: conn} = state) do
    case fetch_ticket(conn, ticket_id) do
      {:error, _} = err ->
        {:reply, err, state}

      {:ok, %{"status" => "CLOSED"}} ->
        {:reply, {:error, :ticket_closed}, state}

      {:ok, ticket} ->
        msg_id = attrs["id"] || EctoLikeUuid.generate()
        now = DateTime.utc_now()
        sender_id = attrs["senderId"] || "SYSTEM"
        sender_type = attrs["senderType"] || "USER"
        content = attrs["content"] || ""

        {:ok, _} =
          Postgrex.query(
            conn,
            """
            INSERT INTO live_chat_messages (id, ticket_id, sender_id, sender_type, content, sent_at)
            VALUES ($1, $2, $3, $4, $5, $6)
            """,
            [msg_id, ticket_id, sender_id, sender_type, content, now]
          )

        next_status =
          if ticket["status"] in ["RESOLVED", "CLOSED"], do: ticket["status"], else: "IN_PROGRESS"

        {:ok, _} =
          Postgrex.query(
            conn,
            "UPDATE support_tickets SET status = $2, updated_at = $3 WHERE id = $1",
            [ticket_id, next_status, now]
          )

        msg = %{
          "id" => msg_id,
          "ticketId" => ticket_id,
          "senderId" => sender_id,
          "senderType" => sender_type,
          "content" => content,
          "sentAt" => DateTime.to_iso8601(now)
        }

        {:reply, {:ok, msg}, state}
    end
  end

  def handle_call({:list_messages, ticket_id}, _from, %{conn: conn} = state) do
    case fetch_ticket(conn, ticket_id) do
      {:error, _} = err ->
        {:reply, err, state}

      {:ok, _} ->
        {:ok, res} =
          Postgrex.query(
            conn,
            "SELECT id, ticket_id, sender_id, sender_type, content, sent_at FROM live_chat_messages WHERE ticket_id = $1 ORDER BY sent_at ASC",
            [ticket_id]
          )

        {:reply, {:ok, Enum.map(res.rows, &row_to_message/1)}, state}
    end
  end

  def handle_call({:resolve_ticket, ticket_id, staff_id, notes}, _from, %{conn: conn} = state) do
    case fetch_ticket(conn, ticket_id) do
      {:error, _} = err ->
        {:reply, err, state}

      {:ok, _} ->
        now = DateTime.utc_now()

        {:ok, _} =
          Postgrex.query(
            conn,
            "UPDATE support_tickets SET status = 'RESOLVED', resolved_at = $2, resolved_by = $3, updated_at = $2 WHERE id = $1",
            [ticket_id, now, staff_id || "STAFF"]
          )

        if is_binary(notes) and String.trim(notes) != "" do
          Postgrex.query(
            conn,
            """
            INSERT INTO live_chat_messages (id, ticket_id, sender_id, sender_type, content, sent_at)
            VALUES ($1, $2, $3, 'STAFF', $4, $5)
            """,
            [EctoLikeUuid.generate(), ticket_id, staff_id || "STAFF", "Xử lý hỗ trợ: " <> notes, now]
          )
        end

        {:reply, fetch_ticket(conn, ticket_id), state}
    end
  end

  def handle_call({:close_ticket, ticket_id, _staff_id}, _from, %{conn: conn} = state) do
    case fetch_ticket(conn, ticket_id) do
      {:error, _} = err ->
        {:reply, err, state}

      {:ok, _} ->
        now = DateTime.utc_now()
        {:ok, _} = Postgrex.query(conn, "UPDATE support_tickets SET status = 'CLOSED', updated_at = $2 WHERE id = $1", [ticket_id, now])
        {:reply, fetch_ticket(conn, ticket_id), state}
    end
  end

  def handle_call({:assign_agent, ticket_id, agent_id}, _from, %{conn: conn} = state) do
    case fetch_ticket(conn, ticket_id) do
      {:error, _} = err ->
        {:reply, err, state}

      {:ok, ticket} ->
        now = DateTime.utc_now()
        next_status = if ticket["status"] == "OPEN", do: "IN_PROGRESS", else: ticket["status"]

        {:ok, _} =
          Postgrex.query(
            conn,
            "UPDATE support_tickets SET assigned_agent_id = $2, status = $3, updated_at = $4 WHERE id = $1",
            [ticket_id, agent_id, next_status, now]
          )

        {:reply, fetch_ticket(conn, ticket_id), state}
    end
  end

  defp fetch_ticket(conn, id) do
    case Postgrex.query(
           conn,
           """
           SELECT id, user_id, subject, description, category, status, priority, assigned_agent_id, resolved_at, resolved_by, created_at, updated_at
           FROM support_tickets WHERE id = $1
           """,
           [id]
         ) do
      {:ok, %{rows: [row]}} -> {:ok, row_to_ticket(row)}
      _ -> {:error, :not_found}
    end
  end

  defp row_to_ticket([id, user_id, subject, desc, cat, status, prio, agent_id, resolved_at, resolved_by, created_at, updated_at]) do
    %{
      "id" => id,
      "userId" => user_id,
      "subject" => subject,
      "description" => desc,
      "category" => cat,
      "status" => status,
      "priority" => prio,
      "assignedAgentId" => agent_id,
      "resolvedAt" => iso(resolved_at),
      "resolvedBy" => resolved_by,
      "createdAt" => iso(created_at),
      "updatedAt" => iso(updated_at)
    }
  end

  defp row_to_message([id, ticket_id, sender_id, sender_type, content, sent_at]) do
    %{
      "id" => id,
      "ticketId" => ticket_id,
      "senderId" => sender_id,
      "senderType" => sender_type,
      "content" => content,
      "sentAt" => iso(sent_at)
    }
  end

  defp iso(nil), do: nil
  defp iso(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp iso(%NaiveDateTime{} = ndt), do: ndt |> DateTime.from_naive!("Etc/UTC") |> DateTime.to_iso8601()
end
