use std::net::SocketAddr;
use std::sync::Arc;

use tokio::signal;
use tonic::transport::Server;

use crypto_signing_otp_service::app::{build_router, AppState};
use crypto_signing_otp_service::grpc::pb::crypto_signing_service_server::CryptoSigningServiceServer;
use crypto_signing_otp_service::grpc::CryptoGrpcServer;
use crypto_signing_otp_service::repo::{
    CryptoStore, InMemoryCryptoStore, InMemoryReplayGuard, PostgresCryptoStore, RedisReplayGuard,
    ReplayGuard,
};

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    tracing_subscriber::fmt()
        .with_env_filter(
            tracing_subscriber::EnvFilter::try_from_default_env()
                .unwrap_or_else(|_| "info,crypto_signing_otp_service=info".into()),
        )
        .init();

    let http_port: u16 = std::env::var("HTTP_PORT")
        .ok()
        .and_then(|v| v.parse().ok())
        .unwrap_or(8098);
    let grpc_port: u16 = std::env::var("GRPC_PORT")
        .ok()
        .and_then(|v| v.parse().ok())
        .unwrap_or(9494);
    let internal_api_key = std::env::var("INTERNAL_API_KEY")
        .unwrap_or_else(|_| "senhong-internal-chatbot-key-2026".to_string());
    let master_key = std::env::var("CRYPTO_MASTER_KEY")
        .unwrap_or_else(|_| "SenHong-Rust-PKI-Master-Key-2026-32B!".to_string());

    let store: Arc<dyn CryptoStore> = match std::env::var("DATABASE_URL") {
        Ok(db_url) if !db_url.trim().is_empty() => {
            let pg = PostgresCryptoStore::connect(&db_url).await?;
            tracing::info!("Connected to PostgreSQL ewallet_crypto_db");
            Arc::new(pg)
        }
        _ => {
            tracing::warn!("DATABASE_URL not set; using InMemoryCryptoStore");
            Arc::new(InMemoryCryptoStore::default())
        }
    };

    let replay_guard: Arc<dyn ReplayGuard> = match std::env::var("REDIS_URL") {
        Ok(redis_url) if !redis_url.trim().is_empty() => {
            match RedisReplayGuard::new(&redis_url) {
                Ok(rg) => {
                    tracing::info!("Configured RedisReplayGuard");
                    Arc::new(rg)
                }
                Err(e) => {
                    tracing::warn!("Redis init failed ({e}); falling back to InMemoryReplayGuard");
                    Arc::new(InMemoryReplayGuard::default())
                }
            }
        }
        _ => Arc::new(InMemoryReplayGuard::default()),
    };

    let state = AppState::with_backends(store, replay_guard, internal_api_key, master_key);
    let router = build_router(state.clone());

    let http_addr: SocketAddr = ([0, 0, 0, 0], http_port).into();
    let grpc_addr: SocketAddr = ([0, 0, 0, 0], grpc_port).into();

    let http_listener = tokio::net::TcpListener::bind(http_addr).await?;
    tracing::info!("crypto-signing-otp-service HTTP listening on {}", http_addr);
    tracing::info!("crypto-signing-otp-service gRPC listening on {}", grpc_addr);

    let http_fut = axum::serve(http_listener, router).with_graceful_shutdown(shutdown_signal());
    let grpc_fut = Server::builder()
        .add_service(CryptoSigningServiceServer::new(CryptoGrpcServer { state }))
        .serve_with_shutdown(grpc_addr, shutdown_signal());

    tokio::try_join!(
        async { http_fut.await.map_err(|e| Box::new(e) as Box<dyn std::error::Error>) },
        async { grpc_fut.await.map_err(|e| Box::new(e) as Box<dyn std::error::Error>) }
    )?;

    Ok(())
}

async fn shutdown_signal() {
    let ctrl_c = async {
        let _ = signal::ctrl_c().await;
    };
    #[cfg(unix)]
    let terminate = async {
        if let Ok(mut sig) = signal::unix::signal(signal::unix::SignalKind::terminate()) {
            sig.recv().await;
        }
    };
    #[cfg(not(unix))]
    let terminate = std::future::pending::<()>();

    tokio::select! {
        _ = ctrl_c => {},
        _ = terminate => {},
    }
}
