defmodule RealtimeChat.StompCodec do
  @moduledoc """
  Minimal STOMP 1.1/1.2 frame codec over WebSocket text frames for drop-in
  compatibility with Mobile (stomp_dart_client) and Web Portal (realtime.ts),
  backed by distributed Phoenix.PubSub on BEAM.
  """

  @spec decode_stream(binary()) :: {[map()], binary()}
  def decode_stream(data) when is_binary(data) do
    do_decode(data, [])
  end

  defp do_decode(data, acc) do
    trimmed = strip_leading_newlines(data)

    if trimmed == "" do
      {Enum.reverse(acc), ""}
    else
      case :binary.match(trimmed, <<0>>) do
        {idx, 1} ->
          raw_frame = binary_part(trimmed, 0, idx)
          rest = binary_part(trimmed, idx + 1, byte_size(trimmed) - idx - 1)

          case parse_frame(raw_frame) do
            nil -> do_decode(rest, acc)
            frame -> do_decode(rest, [frame | acc])
          end

        :nomatch ->
          {Enum.reverse(acc), trimmed}
      end
    end
  end

  defp strip_leading_newlines(<<"\r\n", rest::binary>>), do: strip_leading_newlines(rest)
  defp strip_leading_newlines(<<"\n", rest::binary>>), do: strip_leading_newlines(rest)
  defp strip_leading_newlines(other), do: other

  defp parse_frame(raw_frame) do
    normalized = String.replace(raw_frame, "\r\n", "\n")

    {head_part, body} =
      case String.split(normalized, "\n\n", parts: 2) do
        [h, b] -> {h, b}
        [h] -> {h, ""}
      end

    lines =
      head_part
      |> String.split("\n")
      |> Enum.reject(&(&1 == ""))

    case lines do
      [command | header_lines] ->
        headers =
          Enum.reduce(header_lines, %{}, fn line, map ->
            case String.split(line, ":", parts: 2) do
              [k, v] -> Map.put(map, String.trim(k), String.trim(v))
              _ -> map
            end
          end)

        %{command: String.upcase(String.trim(command)), headers: headers, body: body}

      [] ->
        nil
    end
  end

  @spec encode_connected(String.t()) :: String.t()
  def encode_connected(version \\ "1.2") do
    "CONNECTED\nversion:#{version}\nheart-beat:10000,10000\n\n\0"
  end

  @spec encode_message(String.t(), String.t(), String.t(), String.t()) :: String.t()
  def encode_message(destination, subscription_id, message_id, body) do
    "MESSAGE\n" <>
      "destination:#{destination}\n" <>
      "subscription:#{subscription_id}\n" <>
      "message-id:#{message_id}\n" <>
      "content-type:application/json\n\n" <>
      body <> "\0"
  end

  @spec encode_receipt(String.t()) :: String.t()
  def encode_receipt(receipt_id) do
    "RECEIPT\nreceipt-id:#{receipt_id}\n\n\0"
  end
end
