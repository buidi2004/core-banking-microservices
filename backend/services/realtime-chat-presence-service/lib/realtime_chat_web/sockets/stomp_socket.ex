defmodule RealtimeChatWeb.StompSocket do
  @moduledoc """
  WebSock handler implementing STOMP 1.1/1.2 over raw WebSocket (/ws-native, /ws)
  backed by distributed Phoenix.PubSub so existing Mobile & Web clients work
  seamlessly across multiple BEAM nodes.
  """
  @behaviour WebSock

  alias RealtimeChat.StompCodec
  alias RealtimeChat.PresenceRegistry

  @impl true
  def init(opts) do
    state = %{
      buffer: "",
      subscriptions: %{},
      user_id: opts[:user_id] || "stomp-client",
      connected: false,
      msg_seq: 0
    }

    PresenceRegistry.register(self(), %{
      "transport" => "STOMP",
      "userId" => state.user_id,
      "connectedAt" => DateTime.utc_now() |> DateTime.to_iso8601()
    })

    {:ok, state}
  end

  @impl true
  def handle_in({text, [opcode: :text]}, state) do
    if text in ["\n", "\r\n", ""] do
      {:push, {:text, "\n"}, state}
    else
      {frames, rest} = StompCodec.decode_stream(state.buffer <> text)
      new_state = %{state | buffer: rest}
      Enum.reduce(frames, {:ok, new_state}, &handle_stomp_frame/2)
    end
  end

  def handle_in({_data, [opcode: :binary]}, state), do: {:ok, state}

  defp handle_stomp_frame(frame, {:push, out_frames, state}) do
    case handle_stomp_frame(frame, {:ok, state}) do
      {:ok, s2} -> {:push, out_frames, s2}
      {:push, more, s2} -> {:push, List.wrap(out_frames) ++ List.wrap(more), s2}
      {:stop, reason, s2} -> {:stop, reason, s2}
    end
  end

  defp handle_stomp_frame(%{command: "CONNECT"} = frame, {:ok, state}) do
    handle_connect(frame, state)
  end

  defp handle_stomp_frame(%{command: "STOMP"} = frame, {:ok, state}) do
    handle_connect(frame, state)
  end

  defp handle_stomp_frame(%{command: "SUBSCRIBE", headers: headers}, {:ok, state}) do
    dest = headers["destination"] || ""
    sub_id = headers["id"] || "sub-#{map_size(state.subscriptions)}"

    if dest != "" do
      Phoenix.PubSub.subscribe(RealtimeChat.PubSub, "stomp:" <> dest)
      subs = Map.put(state.subscriptions, sub_id, dest)
      maybe_receipt(headers, %{state | subscriptions: subs})
    else
      maybe_receipt(headers, state)
    end
  end

  defp handle_stomp_frame(%{command: "UNSUBSCRIBE", headers: headers}, {:ok, state}) do
    sub_id = headers["id"]

    case Map.pop(state.subscriptions, sub_id) do
      {nil, subs} ->
        maybe_receipt(headers, %{state | subscriptions: subs})

      {dest, subs} ->
        unless Enum.any?(Map.values(subs), &(&1 == dest)) do
          Phoenix.PubSub.unsubscribe(RealtimeChat.PubSub, "stomp:" <> dest)
        end

        maybe_receipt(headers, %{state | subscriptions: subs})
    end
  end

  defp handle_stomp_frame(%{command: "SEND", headers: headers, body: body}, {:ok, state}) do
    dest = headers["destination"] || ""

    if String.starts_with?(dest, "/topic/") do
      payload =
        case Jason.decode(body) do
          {:ok, decoded} -> decoded
          _ -> %{"raw" => body}
        end

      Phoenix.PubSub.broadcast(RealtimeChat.PubSub, "stomp:" <> dest, {:stomp_broadcast, dest, payload})
    end

    maybe_receipt(headers, state)
  end

  defp handle_stomp_frame(%{command: "DISCONNECT", headers: headers}, {:ok, state}) do
    case headers["receipt"] do
      nil -> {:stop, :normal, state}
      rid -> {:stop, :normal, [{:text, StompCodec.encode_receipt(rid)}], state}
    end
  end

  defp handle_stomp_frame(_frame, {:ok, state}), do: {:ok, state}

  defp handle_connect(%{headers: headers}, state) do
    user_id = headers["user-id"] || headers["login"] || state.user_id

    PresenceRegistry.register(self(), %{
      "transport" => "STOMP",
      "userId" => user_id,
      "connectedAt" => DateTime.utc_now() |> DateTime.to_iso8601()
    })

    {:push, {:text, StompCodec.encode_connected("1.2")}, %{state | connected: true, user_id: user_id}}
  end

  defp maybe_receipt(headers, state) do
    case headers["receipt"] do
      nil -> {:ok, state}
      rid -> {:push, {:text, StompCodec.encode_receipt(rid)}, state}
    end
  end

  @impl true
  def handle_info({:stomp_broadcast, dest, payload}, state) do
    matching_subs =
      state.subscriptions
      |> Enum.filter(fn {_sub_id, sub_dest} -> sub_dest == dest end)

    body = if is_binary(payload), do: payload, else: Jason.encode!(payload)
    seq = state.msg_seq + 1

    frames =
      Enum.map(matching_subs, fn {sub_id, _} ->
        msg_id = "msg-#{seq}-#{System.unique_integer([:positive])}"
        {:text, StompCodec.encode_message(dest, sub_id, msg_id, body)}
      end)

    if frames == [] do
      {:ok, %{state | msg_seq: seq}}
    else
      {:push, frames, %{state | msg_seq: seq}}
    end
  end

  def handle_info(_msg, state), do: {:ok, state}

  @impl true
  def terminate(_reason, _state) do
    PresenceRegistry.unregister(self())
    :ok
  end
end
