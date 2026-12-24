//! Server WebSocket: manda lo stato in proiezione a chi si collega.
//!
//! Per ora ascolta solo su `127.0.0.1` e serve alla finestra del proiettore.
//! Rete locale, permessi e comandi dai telefoni arrivano con la fase 7. I
//! messaggi sono descritti in `docs/protocollo.md`.

mod client;
pub mod protocol;

use std::net::{Ipv4Addr, SocketAddr};
use std::sync::Arc;

use axum::Router;
use axum::extract::{State, WebSocketUpgrade};
use axum::http::{HeaderMap, StatusCode, header};
use axum::response::{IntoResponse, Response};
use axum::routing::get;
use presenter_core::Engine;
use tokio::net::TcpListener;
use tokio::runtime::Runtime;
use tokio::sync::watch;

use protocol::StateMessage;

/// La prima porta da provare. Se è occupata si passa alle successive.
pub const DEFAULT_PORT: u16 = 47470;
const ATTEMPTS: u16 = 20;

/// L'ultimo stato. Chi è lento salta quelli vecchi: ogni messaggio è completo.
type Latest = watch::Receiver<Arc<StateMessage>>;

#[derive(Debug, thiserror::Error)]
pub enum Error {
    #[error("nessuna porta libera per il proiettore")]
    NoFreePort,
    #[error("il server del proiettore non parte: {0}")]
    Io(#[from] std::io::Error),
}

/// Il server. Si ferma quando viene eliminato.
pub struct Server {
    port: u16,
    // Eliminandolo si chiudono tutti i collegamenti.
    _runtime: Runtime,
}

impl Server {
    pub fn start(engine: &Engine) -> Result<Self, Error> {
        let runtime = tokio::runtime::Builder::new_multi_thread()
            .worker_threads(2)
            .thread_name("server")
            .enable_all()
            .build()?;
        let listener = runtime.block_on(bind())?;
        let port = listener.local_addr()?.port();

        let updates = engine.subscribe();
        let (sender, latest) = watch::channel(message(&engine.state()));
        std::thread::Builder::new().name("stato".into()).spawn(move || {
            // Finisce quando non c'è più il motore o il server.
            for state in updates {
                if sender.send(message(&state)).is_err() {
                    break;
                }
            }
        })?;

        let router = Router::new().route("/ws", get(accept)).with_state(latest);
        runtime.spawn(async move { axum::serve(listener, router).await });
        Ok(Self { port, _runtime: runtime })
    }

    pub fn port(&self) -> u16 {
        self.port
    }
}

async fn bind() -> Result<TcpListener, Error> {
    for port in DEFAULT_PORT..DEFAULT_PORT + ATTEMPTS {
        let address = SocketAddr::from((Ipv4Addr::LOCALHOST, port));
        if let Ok(listener) = TcpListener::bind(address).await {
            return Ok(listener);
        }
    }
    Err(Error::NoFreePort)
}

async fn accept(
    State(latest): State<Latest>,
    headers: HeaderMap,
    upgrade: WebSocketUpgrade,
) -> Response {
    // Lo mandano solo i browser: una pagina web qualsiasi aperta su questo PC
    // non deve poter leggere cosa è in proiezione.
    if headers.contains_key(header::ORIGIN) {
        return StatusCode::FORBIDDEN.into_response();
    }
    upgrade
        // I messaggi in arrivo sono piccoli.
        .max_message_size(64 * 1024)
        .on_upgrade(move |socket| client::serve(socket, latest))
}

fn message(state: &presenter_core::State) -> Arc<StateMessage> {
    Arc::new(state.into())
}
