defmodule RealtimeChatWeb.WsUpgradePlug do
  @moduledoc """
  Upgrades /ws-native, /ws (STOMP over WebSocket) and /ws-chat (JSON Live Chat WebSocket)
  via WebSockAdapter before hitting the Phoenix HTTP router.
  """
  @behaviour Plug

  import Plug.Conn

  @impl true
  def init(opts), do: opts

  @impl true
  def call(%{request_path: path} = conn, _opts) when path in ["/ws-native", "/ws", "/ws-native/websocket"] do
    if websocket_upgrade?(conn) do
      conn = fetch_query_params(conn)
      user_id = conn.query_params["userId"] || List.first(get_req_header(conn, "x-user-id")) || "stomp-client"

      conn
      |> WebSockAdapter.upgrade(RealtimeChatWeb.StompSocket, [user_id: user_id], timeout: 120_000)
      |> halt()
    else
      conn
    end
  end

  def call(%{request_path: path} = conn, _opts) when path in ["/ws-chat", "/ws-chat/websocket"] do
    if websocket_upgrade?(conn) do
      conn = fetch_query_params(conn)
      user_id = conn.query_params["userId"] || List.first(get_req_header(conn, "x-user-id")) || "guest"
      role = conn.query_params["role"] || List.first(get_req_header(conn, "x-user-role")) || "ROLE_USER"

      conn
      |> WebSockAdapter.upgrade(RealtimeChatWeb.LiveChatSocket, [user_id: user_id, role: role], timeout: 120_000)
      |> halt()
    else
      conn
    end
  end

  def call(conn, _opts), do: conn

  defp websocket_upgrade?(conn) do
    upgrade = get_req_header(conn, "upgrade") |> Enum.map(&String.downcase/1)
    "websocket" in upgrade
  end
end
