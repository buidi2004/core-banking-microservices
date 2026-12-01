mod domain;
mod grpc;

use std::net::SocketAddr;

use axum::{routing::get, Json, Router};
use serde_json::{json, Value};
use tokio::signal;
use tonic::transport::Server;

use crate::domain::ENGINE_VERSION;
use crate::grpc::pb::card_switch_engine_service_server::CardSwitchEngineServiceServer;
use crate::grpc::SwitchGrpcService;

async fn healthz() -> Json<Value> {
    Json(json!({
        "success": true,
        "message": "UP",
        "data": {
            "status": "UP",
            "service": "card-auth-switch",
            "engineVersion": ENGINE_VERSION
        }
    }))
}

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    tracing_subscriber::fmt()
        .with_env_filter(
            tracing_subscriber::EnvFilter::try_from_default_env()
                .unwrap_or_else(|_| "info,card_auth_switch=info".into()),
        )
        .init();

    let http_port: u16 = std::env::var("HTTP_PORT")
        .ok()
        .and_then(|v| v.parse().ok())
        .unwrap_or(8093);
    let grpc_port: u16 = std::env::var("GRPC_PORT")
        .ok()
        .and_then(|v| v.parse().ok())
        .unwrap_or(9393);

    let http_addr: SocketAddr = ([0, 0, 0, 0], http_port).into();
    let grpc_addr: SocketAddr = ([0, 0, 0, 0], grpc_port).into();

    let app = Router::new()
        .route("/healthz", get(healthz))
        .route("/readyz", get(healthz));

    let http_listener = tokio::net::TcpListener::bind(http_addr).await?;
    tracing::info!("card-auth-switch HTTP health listening on {}", http_addr);
    tracing::info!("card-auth-switch gRPC listening on {}", grpc_addr);

    let http_fut = axum::serve(http_listener, app).with_graceful_shutdown(shutdown_signal());
    let grpc_fut = Server::builder()
        .add_service(CardSwitchEngineServiceServer::new(SwitchGrpcService))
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
