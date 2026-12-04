defmodule RealtimeChatWeb.ErrorJSON do
  def render(template, _assigns) do
    %{success: false, message: Phoenix.Controller.status_message_from_template(template), data: nil}
  end
end
