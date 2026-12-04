defmodule RealtimeChat.Application do
  @moduledoc false
  use Application

  @impl true
  def start(_type, _args) do
    store_module = Application.get_env(:realtime_chat, :store_module, RealtimeChat.Store.Postgres)

    store_children =
      case store_module do
        RealtimeChat.Store.Memory ->
          [RealtimeChat.Store.Memory]

        RealtimeChat.Store.Postgres ->
          pg_opts = Application.get_env(:realtime_chat, :postgres, [])
          [{RealtimeChat.Store.Postgres, pg_opts}]
      end

    children =
      [
        {Phoenix.PubSub, name: RealtimeChat.PubSub},
        RealtimeChat.PresenceRegistry,
        RealtimeChatWeb.Presence
      ] ++
        store_children ++
        [RealtimeChatWeb.Endpoint]

    opts = [strategy: :one_for_one, name: RealtimeChat.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  def config_change(changed, _new, removed) do
    RealtimeChatWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
