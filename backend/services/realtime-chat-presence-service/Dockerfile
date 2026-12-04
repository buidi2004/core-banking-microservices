FROM elixir:1.17-alpine AS builder
WORKDIR /app

RUN apk add --no-cache build-base curl

ENV MIX_ENV=prod
RUN mix local.hex --force && mix local.rebar --force

COPY mix.exs ./
RUN mix deps.get --only prod && mix deps.compile

COPY config ./config
COPY lib ./lib
RUN mix compile && mix release

FROM elixir:1.17-alpine AS test_runner
WORKDIR /app
RUN apk add --no-cache build-base
ENV MIX_ENV=test
RUN mix local.hex --force && mix local.rebar --force
COPY mix.exs ./
RUN mix deps.get && mix deps.compile
COPY config ./config
COPY lib ./lib
COPY test ./test
RUN mix test

FROM alpine:3.24
RUN apk add --no-cache libstdc++ openssl ncurses-libs curl
WORKDIR /app
COPY --from=builder /app/_build/prod/rel/realtime_chat ./
EXPOSE 8097
ENV HTTP_PORT=8097
CMD ["bin/realtime_chat", "start"]
