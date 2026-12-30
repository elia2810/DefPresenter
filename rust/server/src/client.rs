//! Un collegamento, da quando si apre a quando si chiude.

use std::net::IpAddr;
use std::sync::Arc;
use std::time::Duration;

use axum::extract::ws::{Message, WebSocket};
use futures_util::stream::{SplitSink, SplitStream};
use futures_util::{SinkExt, StreamExt};
use serde_json::Value;
use tokio::sync::mpsc;
use tokio::task::spawn_blocking;
use tokio::time::{Instant, interval, timeout};

use crate::Latest;
use crate::hub::{Hub, Outgoing};
use crate::protocol::{
    ClientMessage, ErrorCode, Hello, Role, ServerMessage, StateMessage, VERSION,
};
use crate::requests::{self, Reply};
use crate::views::{MAIN, Viewer};

/// Chi si collega e non si presenta non deve restare lì per sempre.
const HELLO_TIMEOUT: Duration = Duration::from_secs(10);
/// Ogni quanto si chiede se il telefono c'è ancora.
const PING_EVERY: Duration = Duration::from_secs(10);
/// Dopo quanto silenzio si considera andato via, per esempio senza Wi-Fi.
const SILENCE: Duration = Duration::from_secs(25);
/// Quanto si aspetta che il telefono risponda al saluto.
const GOODBYE: Duration = Duration::from_secs(1);

/// Da dove arriva un collegamento.
#[derive(Debug, Clone, Copy)]
pub enum From {
    /// La finestra del proiettore, da una porta che conosce solo la regia.
    Projector,
    Network(IpAddr),
}

/// Il posto di un telefono nell'elenco. Si libera da solo.
struct Seat {
    hub: Arc<Hub>,
    number: u64,
}

impl Drop for Seat {
    fn drop(&mut self) {
        self.hub.leave(self.number);
    }
}

pub async fn serve(mut socket: WebSocket, hub: Arc<Hub>, mut latest: Latest, from: From) {
    let first = timeout(HELLO_TIMEOUT, socket.recv()).await;
    let Ok(Some(Ok(Message::Text(first)))) = first else { return };
    let (sender, mut outgoing) = mpsc::unbounded_channel();
    let joined = read_hello(&first).and_then(|hello| match from {
        From::Projector => {
            let output = hello.output.unwrap_or_else(|| MAIN.into());
            Ok((None, Role::Viewer, Viewer::Output(output)))
        }
        From::Network(address) => hub.join(&hello, address, sender).map(|joined| {
            let viewer = Viewer::Device { id: hello.device_id.clone(), mirroring: false };
            if let Some(name) = joined.new_name {
                let hub = hub.clone();
                // Serve solo all'elenco: se non si salva non è un problema.
                drop(spawn_blocking(move || {
                    hub.engine.library().device_seen(&hello.device_id, &name)
                }));
            }
            (Some(Seat { hub: hub.clone(), number: joined.seat }), joined.role, viewer)
        }),
    });
    let (seat, role, mut viewer) = match joined {
        Ok(joined) => joined,
        Err(error) => {
            let _ = socket.send(text(&ServerMessage::refusal(error))).await;
            let (output, input) = socket.split();
            return close(output, input).await;
        }
    };

    let welcome = ServerMessage::Welcome {
        v: VERSION,
        server_id: hub.server_id.clone(),
        name: hub.name.clone(),
        role,
        state: view(&mut latest, &viewer),
    };
    if socket.send(text(&welcome)).await.is_err() {
        return;
    }

    let (mut output, mut input) = socket.split();
    let mut ping = interval(PING_EVERY);
    let mut heard = Instant::now();
    loop {
        let message = tokio::select! {
            changed = latest.changed() => {
                if changed.is_err() {
                    break;
                }
                text(&ServerMessage::State(view(&mut latest, &viewer)))
            }
            Some(message) = outgoing.recv() => match message {
                Outgoing::Message(message) => text(&message),
                Outgoing::Refuse(error) => {
                    let _ = output.send(text(&ServerMessage::refusal(error))).await;
                    break;
                }
                Outgoing::Close => break,
            },
            _ = ping.tick() => {
                if heard.elapsed() > SILENCE {
                    break;
                }
                Message::Ping(Vec::new().into())
            }
            message = input.next() => {
                heard = Instant::now();
                match message {
                    Some(Ok(Message::Text(message))) => {
                        let before = viewer.clone();
                        let answered =
                            answer(&message, &hub, seat.as_ref(), &mut viewer, &mut output).await;
                        if answered.is_err() {
                            break;
                        }
                        if viewer == before {
                            continue;
                        }
                        text(&ServerMessage::State(view(&mut latest, &viewer)))
                    }
                    Some(Ok(Message::Close(_)) | Err(_)) | None => break,
                    Some(Ok(_)) => continue,
                }
            }
        };
        if output.send(message).await.is_err() {
            break;
        }
    }
    // Il posto si libera prima di salutare: chi guarda l'elenco non aspetta.
    drop(seat);
    close(output, input).await;
}

/// Ciò che vede chi guarda, adesso.
fn view(latest: &mut Latest, viewer: &Viewer) -> StateMessage {
    StateMessage::clone(latest.borrow_and_update().of(viewer))
}

/// Saluta e legge fino alla risposta. Chiudendo con dei messaggi ancora da
/// leggere, Windows butterebbe anche quelli che il telefono sta per ricevere:
/// non saprebbe perché è stato mandato via.
async fn close(mut output: Output, mut input: SplitStream<WebSocket>) {
    let goodbye = async {
        let _ = output.send(Message::Close(None)).await;
        while let Some(Ok(_)) = input.next().await {}
    };
    let _ = timeout(GOODBYE, goodbye).await;
}

fn text(message: &ServerMessage) -> Message {
    Message::Text(message.to_json().into())
}

fn read_hello(text: &str) -> Result<Hello, ErrorCode> {
    let message: Value = serde_json::from_str(text).map_err(|_| ErrorCode::HelloExpected)?;
    if message["type"] != "hello" {
        return Err(ErrorCode::HelloExpected);
    }
    // La versione si guarda per prima: il resto potrebbe essere cambiato.
    if message["v"] != VERSION {
        return Err(ErrorCode::Version);
    }
    serde_json::from_value(message).map_err(|_| ErrorCode::HelloExpected)
}

type Output = SplitSink<WebSocket, Message>;

/// Risponde a un messaggio. I permessi si controllano qui, ogni volta.
async fn answer(
    message: &str,
    hub: &Arc<Hub>,
    seat: Option<&Seat>,
    viewer: &mut Viewer,
    output: &mut Output,
) -> Result<(), axum::Error> {
    let Ok(message) = serde_json::from_str::<Value>(message) else { return Ok(()) };
    let id = message["id"].as_u64();
    let (id, reply): (u64, Reply) = match (serde_json::from_value(message), id) {
        (Ok(ClientMessage::ClaimControl { id, code }), _) => {
            let Some(seat) = seat else {
                let refused = ServerMessage::result(id, Err(ErrorCode::Forbidden));
                return output.send(text(&refused)).await;
            };
            let (hub, number) = (hub.clone(), seat.number);
            let claimed = spawn_blocking(move || hub.claim(number, &code)).await;
            match claimed.unwrap_or(Err((ErrorCode::Internal, 0))) {
                Ok(token) => {
                    let role = ServerMessage::Role { role: Role::Controller, token: Some(token) };
                    output.send(text(&role)).await?;
                    (id, Ok(None))
                }
                Err((error, left)) => {
                    return output.send(text(&ServerMessage::wrong_code(id, error, left))).await;
                }
            }
        }
        (Ok(ClientMessage::Command { id, rev, action }), _) => {
            let hub = hub.clone();
            let run = move || requests::command(&hub.engine, action, rev);
            (id, if allowed(seat) { blocking(run).await } else { Err(ErrorCode::Forbidden) })
        }
        (Ok(ClientMessage::Query { id, query }), _) => {
            let hub = hub.clone();
            let run = move || requests::query(&hub.engine, query);
            (id, if allowed(seat) { blocking(run).await } else { Err(ErrorCode::Forbidden) })
        }
        (Ok(ClientMessage::Mirroring { on }), _) => {
            if let (Viewer::Device { mirroring, .. }, Some(seat)) = (viewer, seat) {
                *mirroring = on;
                hub.set_mirroring(seat.number, on);
            }
            return Ok(());
        }
        (Ok(ClientMessage::Hello(_) | ClientMessage::Unknown), _) | (Err(_), None) => {
            return Ok(());
        }
        // Chi non ha il permesso non deve nemmeno sapere cosa ha sbagliato.
        (Err(_), Some(id)) if !allowed(seat) => (id, Err(ErrorCode::Forbidden)),
        (Err(_), Some(id)) => (id, Err(ErrorCode::BadRequest)),
    };
    output.send(text(&ServerMessage::result(id, reply))).await
}

fn allowed(seat: Option<&Seat>) -> bool {
    seat.is_some_and(|s| s.hub.can_command(s.number))
}

/// Il database può far aspettare: non deve fermare gli altri collegamenti.
async fn blocking<T: Send + 'static>(
    work: impl FnOnce() -> Result<T, ErrorCode> + Send + 'static,
) -> Result<T, ErrorCode> {
    spawn_blocking(work).await.unwrap_or(Err(ErrorCode::Internal))
}
