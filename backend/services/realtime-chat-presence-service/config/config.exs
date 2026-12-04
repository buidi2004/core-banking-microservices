import Config

config :realtime_chat,
  store_module: RealtimeChat.Store.Postgres,
  internal_api_key: "senhong-internal-chatbot-key-2026"

config :realtime_chat, RealtimeChatWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  http: [ip: {0, 0, 0, 0}, port: 8097],
  render_errors: [
    formats: [json: RealtimeChatWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: RealtimeChat.PubSub,
  secret_key_base: "senhong_realtime_phoenix_secret_key_base_2026_must_be_at_least_64_bytes_long_ok"

config :phoenix, :json_library, Jason

import_config "#{config_env()}.exs"
