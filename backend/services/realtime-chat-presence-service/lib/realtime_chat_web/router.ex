defmodule RealtimeChatWeb.Router do
  use Phoenix.Router

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", RealtimeChatWeb do
    pipe_through :api

    get "/healthz", HealthController, :healthz
    get "/readyz", HealthController, :readyz

    get "/api/v1/support/faq", SupportController, :faq
    post "/api/v1/support/tickets", SupportController, :create_ticket
    get "/api/v1/support/tickets", SupportController, :list_tickets
    get "/api/v1/support/admin/tickets", SupportController, :admin_tickets
    get "/api/v1/support/tickets/:id", SupportController, :ticket_detail
    post "/api/v1/support/tickets/:id/messages", SupportController, :add_message
    post "/api/v1/support/tickets/:id/resolve", SupportController, :resolve_ticket
    post "/api/v1/support/tickets/:id/close", SupportController, :close_ticket
    post "/api/v1/support/tickets/:id/assign", SupportController, :assign_agent

    post "/api/v1/live-chat/handover", SupportController, :handover
    get "/api/v1/live-chat/presence", SupportController, :presence
    get "/api/v1/live-chat/rooms", SupportController, :list_tickets
    get "/api/v1/live-chat/admin/rooms", SupportController, :admin_tickets
    post "/api/v1/live-chat/rooms/:id/messages", SupportController, :add_message

    post "/internal/v1/realtime/broadcast", SupportController, :internal_broadcast
  end
end
