FROM rust:1.85-slim-bookworm AS builder
WORKDIR /app

RUN apt-get update && apt-get install -y --no-install-recommends protobuf-compiler && rm -rf /var/lib/apt/lists/*

COPY Cargo.toml build.rs ./
COPY proto ./proto
COPY testdata ./testdata
COPY src ./src

RUN --mount=type=cache,target=/usr/local/cargo/registry \
    --mount=type=cache,target=/usr/local/cargo/git \
    --mount=type=cache,target=/app/target \
    cargo test --release && cargo build --release && mkdir -p /out && cp /app/target/release/card-auth-switch /out/card-auth-switch

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends curl ca-certificates && rm -rf /var/lib/apt/lists/* \
    && groupadd --system app && useradd --system --gid app app
WORKDIR /app
COPY --from=builder /out/card-auth-switch /app/card-auth-switch
USER app
EXPOSE 8093 9393
ENTRYPOINT ["/app/card-auth-switch"]
