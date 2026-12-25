//! Un collegamento, da quando si apre a quando si chiude.

use std::time::Duration;

use axum::extract::ws::{Message, WebSocket};
use futures_util::{SinkExt, StreamExt};

use crate::Latest;
use crate::protocol::{ClientMessage, ErrorCode, Role, ServerMessage, StateMessage, VERSION};

/// Chi si collega e non si presenta non deve restare lì per sempre.
const HELLO_TIMEOUT: Duration = Duration::from_secs(10);

pub async fn serve(mut socket: WebSocket, mut latest: Latest) {
    let hello = tokio::time::timeout(HELLO_TIMEOUT, socket.recv()).await;
    let Ok(Some(Ok(Message::Text(hello)))) = hello else { return };
    let refused = match serde_json::from_str(&hello) {
        Ok(ClientMessage::Hello { v: VERSION, .. }) => None,
        Ok(ClientMessage::Hello { .. }) => Some(ErrorCode::Version),
        _ => Some(ErrorCode::HelloExpected),
    };
    if let Some(error) = refused {
        let message = ServerMessage::Error { error, v: VERSION };
        let _ = socket.send(Message::Text(message.to_json().into())).await;
        let _ = socket.send(Message::Close(None)).await;
        return;
    }

    let state = StateMessage::clone(&latest.borrow_and_update());
    let welcome = ServerMessage::Welcome { v: VERSION, role: Role::Viewer, state };
    if socket.send(Message::Text(welcome.to_json().into())).await.is_err() {
        return;
    }

    let (mut output, mut input) = socket.split();
    loop {
        let reply = tokio::select! {
            changed = latest.changed() => {
                if changed.is_err() {
                    break;
                }
                ServerMessage::State(StateMessage::clone(&latest.borrow_and_update()))
            }
            message = input.next() => match message {
                Some(Ok(Message::Text(text))) => match answer(&text) {
                    Some(reply) => reply,
                    None => continue,
                },
                Some(Ok(Message::Close(_)) | Err(_)) | None => break,
                Some(Ok(_)) => continue,
            },
        };
        if output.send(Message::Text(reply.to_json().into())).await.is_err() {
            break;
        }
    }
}

/// I permessi si controllano qui, a ogni messaggio.
fn answer(text: &str) -> Option<ServerMessage> {
    match serde_json::from_str(text).ok()? {
        ClientMessage::Command { id } | ClientMessage::Query { id } => {
            Some(ServerMessage::Result { id, ok: false, error: Some(ErrorCode::Forbidden) })
        }
        ClientMessage::Hello { .. } | ClientMessage::Unknown => None,
    }
}
