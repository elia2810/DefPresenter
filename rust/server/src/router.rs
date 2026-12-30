//! Le due porte d'ingresso: una per il proiettore e una per la rete.

use std::net::SocketAddr;
use std::sync::Arc;

use axum::Router;
use axum::extract::{ConnectInfo, Path, State, WebSocketUpgrade};
use axum::http::{HeaderMap, StatusCode, header};
use axum::response::{IntoResponse, Response};
use axum::routing::get;

use crate::Latest;
use crate::client::{self, From};
use crate::hub::Hub;
use crate::media;
use crate::web::Web;

type Shared = (Arc<Hub>, Latest);

pub fn projector(hub: Arc<Hub>, latest: Latest) -> Router {
    let accept = async |State(shared): State<Shared>, headers: HeaderMap, up: WebSocketUpgrade| {
        upgrade(shared, &headers, up, From::Projector)
    };
    Router::new().route("/ws", get(accept)).with_state((hub, latest))
}

/// Le pagine web con le slide.
pub fn pages(web: Arc<Web>) -> Router {
    let page = async |State(web): State<Arc<Web>>, Path(key): Path<String>| web.page(&key);
    let frames = async |State(web): State<Arc<Web>>,
                        Path(key): Path<String>,
                        headers: HeaderMap,
                        upgrade: WebSocketUpgrade| {
        if !web.accepts(&key, &headers) {
            return StatusCode::FORBIDDEN.into_response();
        }
        upgrade.max_message_size(1024).on_upgrade(async move |socket| web.serve(&key, socket).await)
    };
    Router::new()
        .route("/live/{key}", get(page))
        .route("/live/{key}/ws", get(frames))
        .with_state(web)
}

pub fn network(hub: Arc<Hub>, latest: Latest) -> Router {
    let accept = async |State(shared): State<Shared>,
                        ConnectInfo(address): ConnectInfo<SocketAddr>,
                        headers: HeaderMap,
                        up: WebSocketUpgrade| {
        upgrade(shared, &headers, up, From::Network(address.ip()))
    };
    // Guardare è libero per chi è sulla rete, come per le parole: qui passano
    // solo gli sfondi che si stanno usando.
    let media = async |State((hub, latest)): State<Shared>,
                       Path(name): Path<String>,
                       headers: HeaderMap| {
        if headers.contains_key(header::ORIGIN) {
            return StatusCode::FORBIDDEN.into_response();
        }
        let folder = hub.engine.library().folder().map(std::path::Path::to_owned);
        let in_use = latest.borrow().uses(&name);
        match folder {
            Some(folder) if in_use => media::send(&folder, &name).await,
            _ => StatusCode::NOT_FOUND.into_response(),
        }
    };
    Router::new()
        .route("/ws", get(accept))
        .route("/media/{name}", get(media))
        .with_state((hub, latest))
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
