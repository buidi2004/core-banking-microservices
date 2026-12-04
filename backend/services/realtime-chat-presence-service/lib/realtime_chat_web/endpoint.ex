defmodule RealtimeChatWeb.Endpoint do
  use Phoenix.Endpoint, otp_app: :realtime_chat

  socket "/socket", RealtimeChatWeb.UserSocket,
    websocket: true,
    longpoll: false

  plug RealtimeChatWeb.WsUpgradePlug

  plug Plug.RequestId
  plug Plug.Logger, log: :info

  plug Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json],
    pass: ["*/*"],
    json_decoder: Jason

  plug RealtimeChatWeb.Router
end
