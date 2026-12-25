//! Il server vero, con client veri.

use std::net::{Ipv4Addr, TcpListener};
use std::time::Duration;

use futures_util::{SinkExt, StreamExt};
use presenter_core::{Action, Engine, Item, Library, SongDraft};
use presenter_server::{DEFAULT_PORT, Server};
use serde_json::{Value, json};
use tokio::net::TcpStream;
use tokio_tungstenite::tungstenite::client::IntoClientRequest;
use tokio_tungstenite::tungstenite::{Error, Message};
use tokio_tungstenite::{MaybeTlsStream, WebSocketStream, connect_async};

type Socket = WebSocketStream<MaybeTlsStream<TcpStream>>;

fn engine() -> (Engine, Item) {
    let mut library = Library::in_memory().unwrap();
    let draft =
        SongDraft { title: "Canto".into(), text: "uno\n\ndue".into(), ..Default::default() };
    let song_id = library.add_song(&draft).unwrap();
    (Engine::new(library), Item::Song { song_id })
}

async fn connect(server: &Server) -> Socket {
    connect_async(format!("ws://127.0.0.1:{}/ws", server.port())).await.unwrap().0
}

async fn send(socket: &mut Socket, message: Value) {
    socket.send(Message::Text(message.to_string().into())).await.unwrap();
}

/// Il prossimo messaggio, o `None` se il server ha chiuso.
async fn receive(socket: &mut Socket) -> Option<Value> {
    let next = tokio::time::timeout(Duration::from_secs(5), socket.next()).await.expect("nulla");
    match next?.ok()? {
        Message::Text(text) => Some(serde_json::from_str(&text).unwrap()),
        _ => None,
    }
}

fn hello(version: u32) -> Value {
    json!({ "type": "hello", "v": version, "device_id": "prova", "form": "projector" })
}

#[tokio::test(flavor = "multi_thread")]
async fn the_state_arrives_at_once_and_at_every_change() {
    let (engine, item) = engine();
    let server = tokio::task::block_in_place(|| Server::start(&engine)).unwrap();
    engine.dispatch(Action::Show { item, index: 0 }, None).unwrap();

    let (mut first, mut second) = (connect(&server).await, connect(&server).await);
    for socket in [&mut first, &mut second] {
        send(socket, hello(1)).await;
        let mut message = receive(socket).await.unwrap();
        assert_eq!((&message["type"], &message["role"]), (&json!("welcome"), &json!("viewer")));
        // Il cambio può arrivare subito dopo il benvenuto.
        if message["state"]["rev"] != 1 {
            message = json!({ "state": receive(socket).await.unwrap() });
        }
        assert_eq!(message["state"]["live"]["slides"][0]["text"], "uno");
    }

    engine.dispatch(Action::Next, None).unwrap();
    for socket in [&mut first, &mut second] {
        let message = receive(socket).await.unwrap();
        assert_eq!((&message["type"], &message["rev"]), (&json!("state"), &json!(2)));
        assert_eq!(message["live"]["index"], 1);
    }
    tokio::task::block_in_place(|| drop(server));
    assert_eq!(receive(&mut first).await, None);
}

#[tokio::test(flavor = "multi_thread")]
async fn nobody_can_command_yet() {
    let (engine, item) = engine();
    let server = tokio::task::block_in_place(|| Server::start(&engine)).unwrap();
    engine.dispatch(Action::Show { item, index: 0 }, None).unwrap();
    let before = engine.state();
    let mut socket = connect(&server).await;
    send(&mut socket, hello(1)).await;
    receive(&mut socket).await.unwrap();
    for (id, kind) in [(1, "command"), (2, "query")] {
        send(&mut socket, json!({ "type": kind, "id": id, "action": "next", "rev": 1 })).await;
        let mut reply = receive(&mut socket).await.unwrap();
        if reply["type"] == "state" {
            reply = receive(&mut socket).await.unwrap();
        }
        let expected = json!({ "type": "result", "id": id, "ok": false, "error": "forbidden" });
        assert_eq!(reply, expected);
    }
    assert_eq!(engine.state(), before);
    tokio::task::block_in_place(|| drop(server));
}

#[tokio::test(flavor = "multi_thread")]
async fn strangers_are_told_why_and_closed() {
    let (engine, _) = engine();
    let server = tokio::task::block_in_place(|| Server::start(&engine)).unwrap();
    for (first, error) in [
        (hello(2), "version"),
        (json!({ "type": "command", "id": 1 }), "hello_expected"),
        (json!("non è un messaggio"), "hello_expected"),
    ] {
        let mut socket = connect(&server).await;
        send(&mut socket, first).await;
        let message = receive(&mut socket).await.unwrap();
        assert_eq!(message, json!({ "type": "error", "error": error, "v": 1 }));
        assert_eq!(receive(&mut socket).await, None);
    }

    // Una pagina web aperta nel browser di questo PC.
    let mut request = format!("ws://127.0.0.1:{}/ws", server.port()).into_client_request().unwrap();
    request.headers_mut().insert("Origin", "https://example.com".parse().unwrap());
    let Err(Error::Http(response)) = connect_async(request).await else { panic!("accettata") };
    assert_eq!(response.status(), 403);
    tokio::task::block_in_place(|| drop(server));
}

#[test]
fn a_busy_port_is_skipped() {
    // Tiene occupata la prima porta, se non lo è già.
    let _busy = TcpListener::bind((Ipv4Addr::LOCALHOST, DEFAULT_PORT));
    let (engine, _) = engine();
    let first = Server::start(&engine).unwrap();
    let second = Server::start(&engine).unwrap();
    assert!(first.port() > DEFAULT_PORT);
    assert_ne!(first.port(), second.port());
}
