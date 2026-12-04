defmodule RealtimeChat.PresenceRegistry do
  @moduledoc """
  Tracks online WebSocket clients (customers & CSKH staff) across live chat sockets.
  """
  use Agent

  def start_link(_opts \\ []) do
    Agent.start_link(fn -> %{} end, name: __MODULE__)
  end

  def register(pid, meta) when is_pid(pid) do
    Agent.update(__MODULE__, &Map.put(&1, pid, meta))
  end

  def unregister(pid) when is_pid(pid) do
    Agent.update(__MODULE__, &Map.delete(&1, pid))
  end

  def list_all do
    Agent.get(__MODULE__, fn state ->
      state
      |> Enum.filter(fn {pid, _} -> Process.alive?(pid) end)
      |> Enum.map(fn {_pid, meta} -> meta end)
    end)
  end
end
