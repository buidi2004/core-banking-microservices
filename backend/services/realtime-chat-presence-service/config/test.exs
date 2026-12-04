import Config

config :realtime_chat,
  store_module: RealtimeChat.Store.Memory,
  internal_api_key: "test-internal-key"

config :realtime_chat, RealtimeChatWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4897],
  server: false

config :logger, level: :warning
