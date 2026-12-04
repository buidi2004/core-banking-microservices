defmodule RealtimeChatWeb.UserSocket do
  use Phoenix.Socket

  channel "support:*", RealtimeChatWeb.SupportChannel

  @impl true
  def connect(params, socket, _connect_info) do
    user_id = params["user_id"] || params["userId"] || "anonymous"
    role = params["role"] || "ROLE_USER"

    socket =
      socket
      |> assign(:user_id, user_id)
      |> assign(:role, role)

    {:ok, socket}
  end

  @impl true
  def id(socket), do: "user_socket:#{socket.assigns.user_id}"
end
