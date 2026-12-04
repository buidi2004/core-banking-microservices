defmodule RealtimeChatWeb.HealthController do
  use Phoenix.Controller, formats: [:json]

  def healthz(conn, _params) do
    json(conn, %{
      success: true,
      message: "UP",
      data: %{
        status: "UP",
        service: "realtime-chat-presence-service",
        language: "elixir",
        framework: "phoenix",
        database: "postgresql"
      },
      errorCode: nil
    })
  end

  def readyz(conn, _params) do
    json(conn, %{success: true, message: "READY", data: %{status: "READY"}, errorCode: nil})
  end
end
