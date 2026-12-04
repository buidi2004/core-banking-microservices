import Config

if config_env() != :test do
  port = String.to_integer(System.get_env("HTTP_PORT") || "8097")
  db_url =
    (System.get_env("DATABASE_URL") ||
       "postgres://realtime_db_user:RealtimeDb%23Secure2026!@postgres-polyglot:5432/ewallet_realtime_db")
    |> String.replace("#", "%23")

  uri = URI.parse(db_url)
  [username, password] = String.split(uri.userinfo || "realtime_db_user:RealtimeDb%23Secure2026!", ":", parts: 2)
  database = String.trim_leading(uri.path || "/ewallet_realtime_db", "/")

  config :realtime_chat,
    internal_api_key: System.get_env("INTERNAL_API_KEY") || "senhong-internal-chatbot-key-2026",
    postgres: [
      hostname: uri.host || "postgres-polyglot",
      port: uri.port || 5432,
      database: database,
      username: URI.decode(username),
      password: URI.decode(password)
    ]

  config :realtime_chat, RealtimeChatWeb.Endpoint,
    http: [ip: {0, 0, 0, 0}, port: port],
    server: true
end
