defmodule RealtimeChat.StompCodecTest do
  use ExUnit.Case, async: true

  alias RealtimeChat.StompCodec

  test "parses CONNECT, SUBSCRIBE, SEND frames and ignores heartbeats" do
    raw =
      "\nCONNECT\naccept-version:1.1,1.2\nheart-beat:10000,10000\n\n\0" <>
        "SUBSCRIBE\nid:sub-0\ndestination:/topic/admin/notifications\nack:auto\n\n\0" <>
        "SEND\ndestination:/app/ping\n\n{\"ok\":true}\0"

    {frames, rest} = StompCodec.decode_stream(raw)
    assert rest == ""
    assert length(frames) == 3

    [connect, sub, send_frame] = frames
    assert connect.command == "CONNECT"
    assert connect.headers["accept-version"] == "1.1,1.2"
    assert sub.command == "SUBSCRIBE"
    assert sub.headers["id"] == "sub-0"
    assert sub.headers["destination"] == "/topic/admin/notifications"
    assert send_frame.command == "SEND"
    assert send_frame.body == "{\"ok\":true}"
  end

  test "keeps incomplete trailing frame in buffer" do
    raw = "SUBSCRIBE\nid:sub-1\ndestination:/topic/transactions\n\n"
    {frames, rest} = StompCodec.decode_stream(raw)
    assert frames == []
    assert rest == raw
  end

  test "encodes CONNECTED and MESSAGE frames with null byte terminator" do
    connected = StompCodec.encode_connected("1.2")
    assert String.starts_with?(connected, "CONNECTED\n")
    assert String.contains?(connected, "version:1.2\n")
    assert String.ends_with?(connected, "\0")

    msg = StompCodec.encode_message("/topic/users/u1/notifications", "sub-1", "msg-1", ~s({"amount":50000}))
    assert String.starts_with?(msg, "MESSAGE\n")
    assert String.contains?(msg, "destination:/topic/users/u1/notifications\n")
    assert String.contains?(msg, "subscription:sub-1\n")
    assert String.contains?(msg, "content-type:application/json\n")
    assert String.ends_with?(msg, ~s({"amount":50000}\0))
  end
end
