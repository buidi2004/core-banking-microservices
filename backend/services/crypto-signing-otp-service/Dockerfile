FROM rust:1-slim-bookworm AS builder
WORKDIR /app

RUN apt-get update && apt-get install -y --no-install-recommends protobuf-compiler && rm -rf /var/lib/apt/lists/*

COPY Cargo.toml build.rs ./
COPY proto ./proto
COPY src ./src
COPY tests ./tests

RUN --mount=type=cache,target=/usr/local/cargo/registry \
    --mount=type=cache,target=/usr/local/cargo/git \
    --mount=type=cache,target=/app/target \
    cargo test --release && cargo build --release && mkdir -p /out && cp /app/target/release/crypto-signing-otp-service /out/crypto-signing-otp-service

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends curl ca-certificates && rm -rf /var/lib/apt/lists/* \
    && groupadd --system app && useradd --system --gid app app
WORKDIR /app
COPY --from=builder /out/crypto-signing-otp-service /app/crypto-signing-otp-service
USER app
EXPOSE 8098 9494
ENTRYPOINT ["/app/crypto-signing-otp-service"]
