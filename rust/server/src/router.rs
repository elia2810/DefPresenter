//! Le due porte d'ingresso: una per il proiettore e una per la rete.

use std::net::SocketAddr;
use std::sync::Arc;

use axum::Router;
use axum::extract::{ConnectInfo, State, WebSocketUpgrade};
use axum::http::{HeaderMap, StatusCode, header};
use axum::response::{IntoResponse, Response};
use axum::routing::get;

use crate::Latest;
use crate::client::{self, From};
use crate::hub::Hub;

type Shared = (Arc<Hub>, Latest);

pub fn projector(hub: Arc<Hub>, latest: Latest) -> Router {
    let accept = async |State(shared): State<Shared>, headers: HeaderMap, up: WebSocketUpgrade| {
        upgrade(shared, &headers, up, From::Projector)
    };
    Router::new().route("/ws", get(accept)).with_state((hub, latest))
}

pub fn network(hub: Arc<Hub>, latest: Latest) -> Router {
    let accept = async |State(shared): State<Shared>,
                        ConnectInfo(address): ConnectInfo<SocketAddr>,
                        headers: HeaderMap,
                        up: WebSocketUpgrade| {
        upgrade(shared, &headers, up, From::Network(address.ip()))
    };
    Router::new().route("/ws", get(accept)).with_state((hub, latest))
}

fn upgrade(
    (hub, latest): Shared,
    headers: &HeaderMap,
    upgrade: WebSocketUpgrade,
    from: From,
) -> Response {
    // Lo mandano solo i browser: una pagina web qualsiasi non deve poter
    // leggere cosa è in proiezione, né provare i codici.
    if headers.contains_key(header::ORIGIN) {
        return StatusCode::FORBIDDEN.into_response();
    }
    upgrade
        // I messaggi in arrivo sono piccoli.
        .max_message_size(64 * 1024)
        .on_upgrade(move |socket| client::serve(socket, hub, latest, from))
}
