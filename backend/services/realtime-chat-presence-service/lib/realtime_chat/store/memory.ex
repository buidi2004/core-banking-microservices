defmodule RealtimeChat.Store.Memory do
  @moduledoc """
  In-memory Agent-backed store for fast deterministic ExUnit TDD tests.
  """
  use Agent
  @behaviour RealtimeChat.Store

  def start_link(_opts \\ []) do
    Agent.start_link(fn -> %{tickets: %{}, messages: %{}} end, name: __MODULE__)
  end

  def reset! do
    if Process.whereis(__MODULE__) do
      Agent.update(__MODULE__, fn _ -> %{tickets: %{}, messages: %{}} end)
    else
      {:ok, _} = start_link([])
    end

    :ok
  end

  @impl true
  def create_ticket(attrs) do
    id = attrs["id"] || EctoLikeUuid.generate()
    now = DateTime.utc_now() |> DateTime.to_iso8601()

    ticket = %{
      "id" => id,
      "userId" => attrs["userId"],
      "subject" => attrs["subject"],
      "description" => attrs["description"] || "",
      "category" => attrs["category"] || "GENERAL",
      "status" => attrs["status"] || "OPEN",
      "priority" => attrs["priority"] || "NORMAL",
      "assignedAgentId" => attrs["assignedAgentId"],
      "resolvedAt" => nil,
      "resolvedBy" => nil,
      "createdAt" => now,
      "updatedAt" => now
    }

    initial_messages =
      case attrs["initialMessages"] do
        list when is_list(list) ->
          Enum.map(list, fn m -> normalize_message(id, m) end)

        _ ->
          initial = attrs["initialMessage"] || ""

          if initial != "" do
            [
              normalize_message(id, %{
                "senderId" => attrs["userId"],
                "senderType" => "USER",
                "content" => initial
              })
            ]
          else
            []
          end
      end

    Agent.update(__MODULE__, fn state ->
      %{
        state
        | tickets: Map.put(state.tickets, id, ticket),
          messages: Map.put(state.messages, id, initial_messages)
      }
    end)

    {:ok, ticket}
  end

  @impl true
  def get_ticket(id) do
    Agent.get(__MODULE__, fn state ->
      case Map.get(state.tickets, id) do
        nil -> {:error, :not_found}
        t -> {:ok, t}
      end
    end)
  end

  @impl true
  def list_user_tickets(user_id) do
    tickets =
      Agent.get(__MODULE__, fn state ->
        state.tickets
        |> Map.values()
        |> Enum.filter(&(&1["userId"] == user_id))
        |> Enum.sort_by(& &1["createdAt"], :desc)
      end)

    {:ok, tickets}
  end

  @impl true
  def list_all_tickets do
    tickets =
      Agent.get(__MODULE__, fn state ->
        state.tickets
        |> Map.values()
        |> Enum.sort_by(& &1["createdAt"], :desc)
      end)

    {:ok, tickets}
  end

  @impl true
  def add_message(ticket_id, msg_attrs) do
    Agent.get_and_update(__MODULE__, fn state ->
      case Map.get(state.tickets, ticket_id) do
        nil ->
          {{:error, :not_found}, state}

        %{"status" => "CLOSED"} ->
          {{:error, :ticket_closed}, state}

        ticket ->
          msg = normalize_message(ticket_id, msg_attrs)
          msgs = Map.get(state.messages, ticket_id, []) ++ [msg]
          now = DateTime.utc_now() |> DateTime.to_iso8601()

          next_status =
            if ticket["status"] in ["RESOLVED", "CLOSED"], do: ticket["status"], else: "IN_PROGRESS"

          updated_ticket = %{ticket | "status" => next_status, "updatedAt" => now}

          new_state = %{
            state
            | tickets: Map.put(state.tickets, ticket_id, updated_ticket),
              messages: Map.put(state.messages, ticket_id, msgs)
          }

          {{:ok, msg}, new_state}
      end
    end)
  end

  @impl true
  def list_messages(ticket_id) do
    Agent.get(__MODULE__, fn state ->
      if Map.has_key?(state.tickets, ticket_id) do
        {:ok, Map.get(state.messages, ticket_id, [])}
      else
        {:error, :not_found}
      end
    end)
  end

  @impl true
  def resolve_ticket(ticket_id, staff_id, resolution_notes) do
    Agent.get_and_update(__MODULE__, fn state ->
      case Map.get(state.tickets, ticket_id) do
        nil ->
          {{:error, :not_found}, state}

        ticket ->
          now = DateTime.utc_now() |> DateTime.to_iso8601()

          updated =
            ticket
            |> Map.put("status", "RESOLVED")
            |> Map.put("resolvedAt", now)
            |> Map.put("resolvedBy", staff_id || "STAFF")
            |> Map.put("updatedAt", now)

          msgs =
            if is_binary(resolution_notes) and String.trim(resolution_notes) != "" do
              note_msg =
                normalize_message(ticket_id, %{
                  "senderId" => staff_id || "STAFF",
                  "senderType" => "STAFF",
                  "content" => "Xử lý hỗ trợ: " <> resolution_notes
                })

              Map.get(state.messages, ticket_id, []) ++ [note_msg]
            else
              Map.get(state.messages, ticket_id, [])
            end

          new_state = %{
            state
            | tickets: Map.put(state.tickets, ticket_id, updated),
              messages: Map.put(state.messages, ticket_id, msgs)
          }

          {{:ok, updated}, new_state}
      end
    end)
  end

  @impl true
  def close_ticket(ticket_id, _staff_id) do
    Agent.get_and_update(__MODULE__, fn state ->
      case Map.get(state.tickets, ticket_id) do
        nil ->
          {{:error, :not_found}, state}

        ticket ->
          now = DateTime.utc_now() |> DateTime.to_iso8601()
          updated = ticket |> Map.put("status", "CLOSED") |> Map.put("updatedAt", now)
          {{:ok, updated}, %{state | tickets: Map.put(state.tickets, ticket_id, updated)}}
      end
    end)
  end

  @impl true
  def assign_agent(ticket_id, agent_id) do
    Agent.get_and_update(__MODULE__, fn state ->
      case Map.get(state.tickets, ticket_id) do
        nil ->
          {{:error, :not_found}, state}

        ticket ->
          now = DateTime.utc_now() |> DateTime.to_iso8601()

          next_status =
            if ticket["status"] == "OPEN", do: "IN_PROGRESS", else: ticket["status"]

          updated =
            ticket
            |> Map.put("assignedAgentId", agent_id)
            |> Map.put("status", next_status)
            |> Map.put("updatedAt", now)

          {{:ok, updated}, %{state | tickets: Map.put(state.tickets, ticket_id, updated)}}
      end
    end)
  end

  defp normalize_message(ticket_id, attrs) do
    %{
      "id" => attrs["id"] || EctoLikeUuid.generate(),
      "ticketId" => ticket_id,
      "senderId" => attrs["senderId"] || "SYSTEM",
      "senderType" => attrs["senderType"] || "USER",
      "content" => attrs["content"] || "",
      "sentAt" => attrs["sentAt"] || DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end
end

defmodule EctoLikeUuid do
  @moduledoc false
  def generate do
    <<u0::32, u1::16, _::4, u2::12, _::2, u3::62>> = :crypto.strong_rand_bytes(16)
    :io_lib.format("~8.16.0b-~4.16.0b-4~3.16.0b-~4.16.0b-~12.16.0b", [
      u0,
      u1,
      u2,
      Bitwise.bor(0x8000, Bitwise.band(Bitwise.bsr(u3, 48), 0x3FFF)),
      Bitwise.band(u3, 0xFFFFFFFFFFFF)
    ])
    |> IO.iodata_to_binary()
  end
end
