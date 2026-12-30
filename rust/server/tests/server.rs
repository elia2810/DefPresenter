//! Il server vero, con client veri. Non si apre mai alla rete.

use std::net::Ipv4Addr;
use std::path::Path;
use std::sync::Arc;
use std::time::{Duration, Instant};

use futures_util::{SinkExt, StreamExt};
use presenter_core::{Action, Engine, Item, Library, NewBible, NewBook, NewVerse, SongDraft};
use presenter_server::{Options, RemoteState, Server, WebState};
use serde_json::{Value, json};
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::TcpStream;
use tokio::task::block_in_place;
use tokio_tungstenite::tungstenite::client::IntoClientRequest;
use tokio_tungstenite::tungstenite::{Error, Message};
use tokio_tungstenite::{MaybeTlsStream, WebSocketStream, connect_async};

/// Un PC con due canti, una Bibbia e il primo canto in proiezione.
struct Pc {
    engine: Arc<Engine>,
    server: Option<Server>,
    port: u16,
}

impl Pc {
    fn new(mut library: Library) -> Self {
        if library.song_count().unwrap() == 0 {
            for title in ["Primo", "Secondo"] {
                let text = "uno\n\ndue\n\ntre".into();
                let draft = SongDraft { title: title.into(), text, ..Default::default() };
                library.add_song(&draft).unwrap();
            }
            let verse = NewVerse { chapter: 3, number: 1, last: 1, text: "Testo".into() };
            let book = NewBook { name: "Libro".into(), verses: vec![verse], ..Default::default() };
            let bible = NewBible { name: "Prova".into(), books: vec![book], ..Default::default() };
            library.add_bible(&bible).unwrap();
        }
        let engine = Arc::new(Engine::new(library));
        let options = Options {
            address: Ipv4Addr::LOCALHOST,
            // Una porta libera qualsiasi.
            first_port: 0,
            web_port: 0,
            announce: false,
            name: "PC di prova".into(),
        };
        let server = block_in_place(|| Server::start(engine.clone(), options)).unwrap();
        let show = Action::Show { item: Item::Song { song_id: 1 }, index: 0 };
        engine.dispatch(show, None).unwrap();
        server.set_remote(true, None);
        let mut pc = Self { engine, server: Some(server), port: 0 };
        pc.port = pc.wait(|r| r.port.is_some()).port.unwrap();
        pc
    }

    fn start() -> Self {
        Self::new(Library::in_memory().unwrap())
    }

    fn server(&self) -> &Server {
        self.server.as_ref().unwrap()
    }

    /// Aspetta che il collegamento sia come serve.
    fn wait(&self, right: impl Fn(&RemoteState) -> bool) -> RemoteState {
        let states = self.server().subscribe();
        let end = Instant::now() + Duration::from_secs(8);
        let mut last = None;
        while let Ok(state) = states.recv_timeout(end.saturating_duration_since(Instant::now())) {
            if right(&state) {
                return state;
            }
            last = Some(state);
        }
        panic!("non succede: {last:?}");
    }

    async fn open(&self) -> Phone {
        let address = format!("ws://127.0.0.1:{}/ws", self.port);
        Phone { socket: connect_async(address).await.unwrap().0, role: String::new() }
    }

    async fn join(&self, id: &str, token: Option<&str>) -> Phone {
        let mut phone = self.open().await;
        phone.send(hello(id, token)).await;
        let welcome = phone.receive().await.unwrap();
        assert_eq!((&welcome["type"], &welcome["v"]), (&json!("welcome"), &json!(1)));
        assert_eq!(welcome["name"], "PC di prova");
        phone.role = welcome["role"].as_str().unwrap().into();
        phone
    }

    /// Un telefono che ha già scritto il codice giusto, con il suo token.
    async fn join_and_claim(&self, id: &str) -> (Phone, String) {
        let mut phone = self.join(id, None).await;
        let code = self.wait(|_| true).code;
        phone.send(json!({ "type": "claim_control", "id": 1, "code": code })).await;
        let role = phone.receive_type("role").await;
        assert_eq!(role["role"], "controller");
        assert_eq!(phone.receive_type("result").await["ok"], true);
        (phone, role["token"].as_str().unwrap().into())
    }
}

impl Drop for Pc {
    fn drop(&mut self) {
        // Chiudere il server aspetta: qui dentro va detto a tokio.
        block_in_place(|| drop(self.server.take()));
    }
}

struct Phone {
    socket: WebSocketStream<MaybeTlsStream<TcpStream>>,
    role: String,
}

impl Phone {
    async fn send(&mut self, message: Value) {
        self.socket.send(Message::Text(message.to_string().into())).await.unwrap();
    }

    /// Il prossimo messaggio, o `None` se il PC ha chiuso.
    async fn receive(&mut self) -> Option<Value> {
        loop {
            let next = tokio::time::timeout(Duration::from_secs(5), self.socket.next());
            match next.await.expect("nessun messaggio")?.ok()? {
                Message::Text(text) => return Some(serde_json::from_str(&text).unwrap()),
                Message::Ping(_) | Message::Pong(_) => {}
                _ => return None,
            }
        }
    }

    /// Il prossimo messaggio di questo tipo, saltando gli altri.
    async fn receive_type(&mut self, kind: &str) -> Value {
        loop {
            let message = self.receive().await.expect("chiuso");
            if message["type"] == kind {
                return message;
            }
        }
    }

    async fn ask(&mut self, message: Value) -> Value {
        let id = message["id"].clone();
        self.send(message).await;
        let result = self.receive_type("result").await;
        assert_eq!(result["id"], id);
        result
    }
}

fn hello(id: &str, token: Option<&str>) -> Value {
    let name = format!("Telefono {id}");
    json!({ "type": "hello", "v": 1, "device_id": id, "name": name, "form": "phone", "token": token })
}

fn command(id: u64, action: &str) -> Value {
    json!({ "type": "command", "id": id, "action": action })
}

/// Tutto ciò che un telefono può chiedere, più un po' di messaggi storti.
fn everything() -> Vec<Value> {
    let mut messages = vec![
        json!({ "type": "command", "id": 1, "action": "show", "item": { "kind": "song", "song_id": 2 } }),
        json!({ "type": "command", "id": 2, "action": "goto", "index": 2 }),
        json!({ "type": "command", "id": 3, "action": "black", "on": true }),
        json!({ "type": "command", "id": 4, "action": "next", "rev": 1, "role": "controller" }),
        json!({ "type": "command", "id": 5, "action": "inventato" }),
        json!({ "type": "query", "id": 6, "what": "songs", "text": "" }),
        json!({ "type": "query", "id": 7, "what": "song", "song_id": 1 }),
        json!({ "type": "query", "id": 8, "what": "books" }),
        json!({ "type": "query", "id": 9, "what": "chapter", "book_id": 1, "chapter": 3 }),
    ];
    messages.extend(["next", "prev", "clear"].map(|a| command(10, a)));
    messages.push(json!({ "type": "query", "id": 11, "what": "bibles" }));
    messages
}

#[tokio::test(flavor = "multi_thread")]
async fn a_viewer_sees_everything_and_changes_nothing() {
    let pc = Pc::start();
    let before = pc.engine.state();
    // Un token inventato, o quello di un altro, non serve a nulla.
    let (_other, token) = pc.join_and_claim("regia").await;
    for (id, token) in [("curioso", None), ("furbo", Some("0000")), ("ladro", Some(&*token))] {
        let mut phone = pc.join(id, token).await;
        assert_eq!(phone.role, "viewer", "{id}");
        for message in everything() {
            let result = phone.ask(message.clone()).await;
            assert_eq!(result["ok"], false, "{message}");
            assert_eq!(result["error"], "forbidden", "{message}");
            assert_eq!(result.get("data"), None);
        }
        // Presentarsi di nuovo, o parlare a caso, non cambia le cose.
        phone.send(hello("regia", None)).await;
        phone.send(json!({ "type": "role", "role": "controller" })).await;
        phone.send(json!([1, 2, 3])).await;
        assert_eq!(phone.ask(command(20, "next")).await["error"], "forbidden");
    }
    assert_eq!(pc.engine.state(), before);

    // Ma i cambi arrivano.
    let mut phone = pc.join("curioso", None).await;
    pc.engine.dispatch(Action::Next, None).unwrap();
    let state = phone.receive_type("state").await;
    assert_eq!((&state["live"]["index"], &state["live"]["song_id"]), (&json!(1), &json!(1)));
}

#[tokio::test(flavor = "multi_thread")]
async fn with_the_code_a_phone_commands_and_searches() {
    let pc = Pc::start();
    let (mut phone, _) = pc.join_and_claim("regia").await;

    let songs =
        phone.ask(json!({ "type": "query", "id": 2, "what": "songs", "text": "sec" })).await;
    assert_eq!(songs["data"], json!([{ "id": 2, "title": "Secondo", "author": "" }]));
    let song = phone.ask(json!({ "type": "query", "id": 3, "what": "song", "song_id": 2 })).await;
    assert_eq!(song["data"]["slides"][2]["text"], "tre");
    let bibles = phone.ask(json!({ "type": "query", "id": 4, "what": "bibles" })).await;
    assert_eq!(bibles["data"][0]["active"], true);
    let books = phone.ask(json!({ "type": "query", "id": 5, "what": "books" })).await;
    assert_eq!(books["data"][0]["chapters"], json!([3]));
    let book = &books["data"][0]["id"];
    let chapter =
        json!({ "type": "query", "id": 6, "what": "chapter", "book_id": book, "chapter": 3 });
    assert_eq!(phone.ask(chapter).await["data"]["slides"][0]["reference"], "Libro 3:1");

    let show = json!({ "type": "command", "id": 7, "action": "show",
        "item": { "kind": "chapter", "book_id": book, "chapter": 3 }, "index": 0 });
    assert_eq!(phone.ask(show).await["ok"], true);
    assert_eq!(phone.receive_type("state").await["live"]["title"], "Libro 3");

    for (message, error) in [
        (json!({ "type": "command", "id": 8, "action": "next", "rev": 0 }), "stale"),
        (command(9, "next"), "at_end"),
        (command(10, "prev"), "at_start"),
        (json!({ "type": "command", "id": 11, "action": "goto", "index": 9 }), "not_found"),
        (json!({ "type": "query", "id": 12, "what": "song", "song_id": 99 }), "not_found"),
        (command(13, "inventato"), "bad_request"),
        (json!({ "type": "command", "id": 14, "action": "show" }), "bad_request"),
    ] {
        assert_eq!(phone.ask(message.clone()).await["error"], error, "{message}");
    }
    assert_eq!(phone.ask(command(15, "clear")).await["ok"], true);
    assert_eq!(phone.ask(command(16, "next")).await["error"], "nothing_live");
}

#[tokio::test(flavor = "multi_thread")]
async fn wrong_codes_run_out() {
    let pc = Pc::start();
    let code = pc.wait(|_| true).code;
    let wrong = if code == "000000" { "111111" } else { "000000" };
    let claim = |code: &str| json!({ "type": "claim_control", "id": 1, "code": code });
    // Cambiare telefono non basta: l'indirizzo è lo stesso.
    for (id, left) in [("a", 4), ("a", 3), ("b", 2), ("c", 1), ("d", 0)] {
        let mut phone = pc.join(id, None).await;
        let result = phone.ask(claim(wrong)).await;
        assert_eq!(
            (&result["error"], &result["attempts_left"]),
            (&json!("wrong_code"), &json!(left))
        );
    }
    let mut phone = pc.join("e", None).await;
    let result = phone.ask(claim(&code)).await;
    assert_eq!(result["error"], "too_many_attempts", "neanche con quello giusto");
    assert_eq!(phone.ask(command(2, "next")).await["error"], "forbidden");
    // Dal PC il permesso si può sempre dare.
    pc.server().set_permission("e", true).unwrap();
    assert_eq!(phone.receive_type("role").await["role"], "controller");
    assert_eq!(phone.ask(command(3, "next")).await["ok"], true);
}

#[tokio::test(flavor = "multi_thread")]
async fn a_new_code_replaces_the_old_one() {
    let pc = Pc::start();
    let (mut before, _) = pc.join_and_claim("prima").await;
    let old = pc.wait(|_| true).code;
    pc.server().new_code();
    let new = pc.wait(|r| r.code != old).code;
    let mut phone = pc.join("dopo", None).await;
    let claim = |code: &str| json!({ "type": "claim_control", "id": 1, "code": code });
    assert_eq!(phone.ask(claim(&old)).await["error"], "wrong_code");
    // Anche scritto come si legge sul PC.
    assert_eq!(phone.ask(claim(&format!("{} {}", &new[..3], &new[3..]))).await["ok"], true);
    // Chi aveva già il permesso lo conserva.
    assert_eq!(before.ask(command(2, "next")).await["ok"], true);
}

#[tokio::test(flavor = "multi_thread")]
async fn the_permission_survives_a_restart_until_removed() {
    let folder = tempfile::tempdir().unwrap();
    let open = |path: &Path| Pc::new(Library::open(path).unwrap());
    let path = folder.path().join("libreria.db");
    let pc = open(&path);
    let (phone, token) = pc.join_and_claim("regia").await;
    drop(phone);
    pc.wait(|r| r.devices.len() == 1 && !r.devices[0].connected);
    drop(pc);

    let pc = open(&path);
    let state = pc.wait(|_| true);
    assert_eq!(state.devices[0].name, "Telefono regia");
    assert!(state.devices[0].can_command && !state.devices[0].connected);
    let mut phone = pc.join("regia", Some(&token)).await;
    assert_eq!(phone.role, "controller");
    assert_eq!(phone.ask(command(1, "next")).await["ok"], true);

    // Tolto il permesso, vale dal messaggio dopo e anche tornando.
    pc.server().set_permission("regia", false).unwrap();
    assert_eq!(phone.receive_type("role").await, json!({ "type": "role", "role": "viewer" }));
    assert_eq!(phone.ask(command(2, "next")).await["error"], "forbidden");
    assert_eq!(pc.join("regia", Some(&token)).await.role, "viewer");

    let (mut phone, token) = pc.join_and_claim("regia").await;
    pc.server().remove_device("regia").unwrap();
    assert_eq!(phone.receive_type("error").await["error"], "removed");
    assert!(phone.receive().await.is_none());
    pc.wait(|r| r.devices.is_empty());
    assert_eq!(pc.join("regia", Some(&token)).await.role, "viewer");
}

/// Se il PC chiude con dei messaggi ancora da leggere, Windows butta anche
/// quelli già spediti.
#[tokio::test(flavor = "multi_thread")]
async fn who_is_sent_away_knows_why() {
    let pc = Pc::start();
    // Più di quanto il PC legge in una volta sola.
    let long = json!({ "type": "altro", "text": "x".repeat(60_000) }).to_string();
    for _ in 0..5 {
        let mut phone = pc.open().await;
        let old = json!({ "type": "hello", "v": 99, "device_id": "vecchio" });
        phone.socket.feed(Message::Text(old.to_string().into())).await.unwrap();
        for _ in 0..10 {
            phone.socket.feed(Message::Text(long.clone().into())).await.unwrap();
        }
        phone.socket.flush().await.unwrap();
        assert_eq!(phone.receive_type("error").await["error"], "version");
        assert!(phone.receive().await.is_none());
    }
}

#[tokio::test(flavor = "multi_thread")]
async fn the_same_phone_has_one_place() {
    let pc = Pc::start();
    let (mut first, token) = pc.join_and_claim("regia").await;
    // Chi finge di essere quel telefono non può scacciarlo.
    let mut fake = pc.join("regia", None).await;
    assert_eq!(first.ask(command(1, "next")).await["ok"], true);
    assert_eq!(fake.ask(command(1, "next")).await["error"], "forbidden");
    assert_eq!(pc.wait(|_| true).devices.len(), 1);
    // Quello vero che torna prende il posto di tutti e due.
    let mut again = pc.join("regia", Some(&token)).await;
    for old in [&mut first, &mut fake] {
        while old.receive().await.is_some() {}
    }
    assert_eq!(again.ask(command(2, "prev")).await["ok"], true);
}

#[tokio::test(flavor = "multi_thread")]
async fn switched_off_nobody_gets_in() {
    let pc = Pc::start();
    let mut phone = pc.join("curioso", None).await;
    let state = pc.wait(|r| r.devices.len() == 1);
    assert!(state.enabled && !state.devices[0].can_command);
    pc.server().set_remote(false, None);
    assert!(phone.receive().await.is_none(), "nessuna spiegazione: riproverà da solo");
    let state = pc.wait(|r| !r.enabled && r.devices.is_empty());
    assert_eq!((state.port, state.qr), (None, None));
    let closed = connect_async(format!("ws://127.0.0.1:{}/ws", pc.port)).await;
    assert!(closed.is_err());

    // Il proiettore intanto continua, su una porta sua, ma non comanda.
    let address = format!("ws://127.0.0.1:{}/ws", pc.server().projector_port());
    let mut projector =
        Phone { socket: connect_async(address).await.unwrap().0, role: String::new() };
    projector.send(json!({ "type": "hello", "v": 1, "device_id": "p", "form": "projector" })).await;
    assert_eq!(projector.receive().await.unwrap()["state"]["live"]["title"], "Primo");
    let code = state.code;
    let claim = json!({ "type": "claim_control", "id": 1, "code": code });
    assert_eq!(projector.ask(claim).await["error"], "forbidden");
    assert_eq!(projector.ask(command(2, "next")).await["error"], "forbidden");
    assert!(pc.wait(|_| true).devices.is_empty(), "non è un telefono");
}

#[tokio::test(flavor = "multi_thread")]
async fn strangers_are_told_why_and_closed() {
    let pc = Pc::start();
    for (first, error) in [
        (json!({ "type": "hello", "v": 2, "altro": true }), "version"),
        (json!({ "type": "hello", "v": 1, "device_id": "" }), "hello_expected"),
        (json!({ "type": "hello", "v": 1 }), "hello_expected"),
        (command(1, "next"), "hello_expected"),
        (json!("non è un messaggio"), "hello_expected"),
    ] {
        let mut phone = pc.open().await;
        phone.send(first).await;
        let message = phone.receive().await.unwrap();
        assert_eq!(message, json!({ "type": "error", "error": error, "v": 1 }));
        assert!(phone.receive().await.is_none());
    }
    // Una pagina web aperta in un browser.
    for port in [pc.port, pc.server().projector_port()] {
        let mut request = format!("ws://127.0.0.1:{port}/ws").into_client_request().unwrap();
        request.headers_mut().insert("Origin", "https://example.com".parse().unwrap());
        let Err(Error::Http(response)) = connect_async(request).await else { panic!("accettata") };
        assert_eq!(response.status(), 403);
    }
}

#[tokio::test(flavor = "multi_thread")]
async fn names_come_out_clean() {
    let pc = Pc::start();
    let mut phone = pc.open().await;
    let name = format!("  Tele\u{0}fono\n\n{}", "x".repeat(500));
    phone.send(json!({ "type": "hello", "v": 1, "device_id": "a", "name": name })).await;
    phone.receive().await.unwrap();
    let state = pc.wait(|r| r.devices.len() == 1);
    assert!(state.devices[0].name.starts_with("Tele fono xxx"));
    assert_eq!(state.devices[0].name.chars().count(), 60);
    let mut tablet = pc.open().await;
    tablet.send(json!({ "type": "hello", "v": 1, "device_id": "b", "form": "tablet" })).await;
    let state = pc.wait(|r| r.devices.len() == 2);
    let tablet = state.devices.iter().find(|d| d.tablet).unwrap();
    assert_eq!(tablet.name, "Tablet");
}

#[tokio::test(flavor = "multi_thread")]
async fn who_can_search_knows_when_the_library_changes() {
    let pc = Pc::start();
    let (mut phone, _) = pc.join_and_claim("regia").await;
    let mut viewer = pc.join("curioso", None).await;
    // Il primo controllo prende nota, i successivi confrontano.
    tokio::time::sleep(Duration::from_millis(1600)).await;
    let draft = SongDraft { title: "Terzo".into(), text: "x".into(), ..Default::default() };
    pc.engine.library().add_song(&draft).unwrap();
    phone.receive_type("library_changed").await;
    let songs = phone.ask(json!({ "type": "query", "id": 2, "what": "songs" })).await;
    assert_eq!(songs["data"].as_array().unwrap().len(), 3);
    // A chi guarda soltanto non si dice.
    pc.engine.dispatch(Action::Next, None).unwrap();
    assert_eq!(viewer.receive().await.unwrap()["type"], "state");
}

/// Il criterio del piano: 50 telefoni vedono il cambio in meno di 200 ms.
#[tokio::test(flavor = "multi_thread")]
async fn fifty_phones_follow_quickly() {
    let pc = Pc::start();
    let (mut leader, _) = pc.join_and_claim("regia").await;
    let mut phones = Vec::new();
    for i in 0..50 {
        phones.push(pc.join(&format!("telefono {i}"), None).await);
    }
    let mut slowest = Duration::ZERO;
    for (id, action) in [(1, "next"), (2, "next"), (3, "prev"), (4, "next")] {
        let start = Instant::now();
        leader.send(command(id, action)).await;
        let waiting = phones.iter_mut().map(|phone| async move {
            let state = phone.receive_type("state").await;
            (state["rev"].as_u64().unwrap(), start.elapsed())
        });
        let seen = futures_util::future::join_all(waiting).await;
        assert!(seen.iter().all(|(rev, _)| *rev == id + 1), "{seen:?}");
        slowest = slowest.max(seen.iter().map(|(_, time)| *time).max().unwrap());
    }
    println!("il più lento: {slowest:?}");
    assert!(slowest < Duration::from_millis(200), "{slowest:?}");
}

#[tokio::test(flavor = "multi_thread")]
async fn a_busy_port_is_skipped() {
    let busy = std::net::TcpListener::bind((Ipv4Addr::LOCALHOST, 0)).unwrap();
    let first_port = busy.local_addr().unwrap().port();
    let options = Options {
        address: Ipv4Addr::LOCALHOST,
        first_port,
        web_port: 0,
        announce: false,
        name: "PC".into(),
    };
    let engine = Arc::new(Engine::new(Library::in_memory().unwrap()));
    let server = Some(block_in_place(|| Server::start(engine.clone(), options)).unwrap());
    server.as_ref().unwrap().set_remote(true, None);
    let pc = Pc { engine, server, port: 0 };
    assert!(pc.wait(|r| r.port.is_some()).port.unwrap() > first_port);
}

/// Una richiesta HTTP semplice: lo stato e il corpo della risposta.
async fn download(port: u16, path: &str, extra: &str) -> (u16, Vec<u8>) {
    let mut stream = TcpStream::connect(("127.0.0.1", port)).await.unwrap();
    let request = format!("GET {path} HTTP/1.1\r\nHost: pc\r\nConnection: close\r\n{extra}\r\n");
    stream.write_all(request.as_bytes()).await.unwrap();
    let mut answer = Vec::new();
    stream.read_to_end(&mut answer).await.unwrap();
    let head = answer.windows(4).position(|w| w == b"\r\n\r\n").unwrap();
    let status = String::from_utf8_lossy(&answer[9..12]).parse().unwrap();
    (status, answer[head + 4..].to_vec())
}

#[tokio::test(flavor = "multi_thread")]
async fn only_the_backgrounds_in_use_can_be_downloaded() {
    let folder = tempfile::tempdir().unwrap();
    let video: Vec<u8> = (0..300_000u32).map(|i| (i % 251) as u8).collect();
    std::fs::write(folder.path().join("slide-1.mp4"), &video).unwrap();
    std::fs::write(folder.path().join("slide-2.jpg"), b"non in uso").unwrap();
    let pc = Pc::new(Library::open(folder.path().join("libreria.db")).unwrap());
    assert_eq!(download(pc.port, "/media/slide-1.mp4", "").await.0, 404, "non ancora in uso");

    let mut phone = pc.join("specchio", None).await;
    let idle = r#"{"kind":"video","video":"slide-1.mp4"}"#;
    pc.engine.set_setting("idle_screen", idle).unwrap();
    let state = phone.receive_type("state").await;
    assert_eq!(state["media"], json!(["slide-1.mp4"]));

    let (status, body) = download(pc.port, "/media/slide-1.mp4", "").await;
    assert_eq!(status, 200);
    assert!(body == video, "arriva identico");
    for path in [
        "/media/slide-2.jpg",
        "/media/libreria.db",
        "/media/..%2Flibreria.db",
        "/media/..%5Clibreria.db",
        "/media/",
        "/media/slide-1.mp4/",
        "/",
    ] {
        assert_eq!(download(pc.port, path, "").await.0, 404, "{path}");
    }
    // Una pagina web non deve poterlo leggere.
    let browser = "Origin: http://sito.example\r\n";
    assert_eq!(download(pc.port, "/media/slide-1.mp4", browser).await.0, 403);
}

#[tokio::test(flavor = "multi_thread")]
async fn a_mirror_gets_the_look_chosen_for_it() {
    let pc = Pc::start();
    let themes = r#"[{"id":"classico"},{"id":"palco"}]"#;
    pc.engine.set_setting("slide_styles", themes).unwrap();
    let mut phone = pc.join("specchio", None).await;
    let outputs = r#"[{"id":"m","device":"specchio","songs":"palco"}]"#;
    pc.engine.set_setting("outputs", outputs).unwrap();
    assert_eq!(phone.receive_type("state").await["style"]["id"], "classico");

    phone.send(json!({ "type": "mirroring", "on": true })).await;
    assert_eq!(phone.receive_type("state").await["style"]["id"], "palco");
    pc.wait(|r| r.devices.iter().any(|d| d.mirroring));
    phone.send(json!({ "type": "mirroring", "on": false })).await;
    assert_eq!(phone.receive_type("state").await["style"]["id"], "classico");
    pc.wait(|r| r.devices.iter().all(|d| !d.mirroring));
}

/// Lo stato delle pagine web, quando è quello giusto.
fn wait_web(server: &Server, right: impl Fn(&WebState) -> bool) -> WebState {
    let states = server.subscribe_web();
    loop {
        let state = states.recv_timeout(Duration::from_secs(5)).expect("non succede");
        if right(&state) {
            return state;
        }
    }
}

#[tokio::test(flavor = "multi_thread")]
async fn the_web_page_shows_the_frames_of_its_output() {
    let pc = Pc::start();
    let port = wait_web(pc.server(), |w| w.port.is_some()).port.unwrap();
    assert_eq!(download(port, "/live/chiave", "").await.0, 404);
    pc.server().set_web_pages(&["chiave".into()]);
    pc.server().show_on_web("chiave", b"prima".into());
    let (status, page) = download(port, "/live/chiave", "").await;
    assert_eq!(status, 200);
    assert!(String::from_utf8(page).unwrap().contains("WebSocket"));
    assert_eq!(download(port, "/live/altra", "").await.0, 404);
    // Con i telefoni accesi si apre anche da un altro PC.
    assert_eq!(download(pc.port, "/live/chiave", "").await.0, 200);

    let open = |origin: &str| {
        let address = format!("ws://127.0.0.1:{port}/live/chiave/ws");
        let mut request = address.into_client_request().unwrap();
        request.headers_mut().insert("Origin", origin.parse().unwrap());
        connect_async(request)
    };
    assert!(open("http://sito.example").await.is_err(), "un altro sito non legge nulla");
    let (mut socket, _) = open(&format!("http://127.0.0.1:{port}")).await.unwrap();
    let mut frame = async || loop {
        match socket.next().await {
            Some(Ok(Message::Binary(frame))) => return Some(frame.to_vec()),
            Some(Ok(Message::Ping(_))) => {}
            _ => return None,
        }
    };
    assert_eq!(frame().await.unwrap(), b"prima");
    wait_web(pc.server(), |w| w.viewers["chiave"] == 1);
    pc.server().show_on_web("chiave", b"seconda".into());
    assert_eq!(frame().await.unwrap(), b"seconda");
    pc.server().set_web_pages(&[]);
    assert!(frame().await.is_none(), "tolta la pagina si chiude");
}
