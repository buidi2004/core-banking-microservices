FROM rust:1.85-slim-bookworm AS builder
WORKDIR /app

RUN apt-get update && apt-get install -y --no-install-recommends protobuf-compiler && rm -rf /var/lib/apt/lists/*

COPY Cargo.toml build.rs ./
COPY proto ./proto
COPY testdata ./testdata
COPY src ./src

RUN cargo test --release && cargo build --release

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends curl ca-certificates && rm -rf /var/lib/apt/lists/* \
    && groupadd --system app && useradd --system --gid app app
WORKDIR /app
COPY --from=builder /app/target/release/card-auth-switch /app/card-auth-switch
USER app
EXPOSE 8093 9393
ENTRYPOINT ["/app/card-auth-switch"]
