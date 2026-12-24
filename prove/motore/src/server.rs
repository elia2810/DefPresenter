//! Server WebSocket di prova. Lo stato vive solo qui.
use axum::Router;
use axum::extract::ws::{Message, WebSocket, WebSocketUpgrade};
use axum::routing::get;
use futures_util::{SinkExt, StreamExt};
use serde_json::{Value, json};
use std::net::{IpAddr, UdpSocket};
use std::sync::{LazyLock, Mutex};
use tokio::sync::broadcast;

pub const SLIDES: [(&str, &str); 4] = [
    ("Strofa 1", "Qui va la prima riga della strofa,\npoi una seconda riga un poco più lunga,\nuna terza riga breve,\ne la quarta chiude il pensiero."),
    ("Ritornello", "Il ritornello ha due righe,\nfacili da ricordare."),
    ("Accenti", "È già così: perché, più, città, òàùèìé."),
    ("Nitidezza", "#pattern"),
];

#[derive(Clone, Default)]
pub struct State {
    pub rev: u64,
    pub index: usize,
    pub black: bool,
    pub clients: Vec<Value>,
}

impl State {
    pub fn json(&self) -> Value {
        json!({"type":"state","rev":self.rev,"black":self.black,"index":self.index,
            "slides": SLIDES.iter().map(|(l, t)| json!({"label":l,"text":t})).collect::<Vec<_>>(),
            "clients": self.clients})
    }
}

pub struct Engine {
    pub state: Mutex<State>,
    pub tx: broadcast::Sender<String>,
}

pub static ENGINE: LazyLock<Engine> = LazyLock::new(|| Engine {
    state: Mutex::new(State { rev: 1, ..Default::default() }),
    tx: broadcast::channel(256).0,
});
static RT: LazyLock<tokio::runtime::Runtime> = LazyLock::new(|| {
    tokio::runtime::Builder::new_multi_thread().worker_threads(2).enable_all().build().unwrap()
});

pub fn change(f: impl FnOnce(&mut State)) {
    let msg = {
        let mut s = ENGINE.state.lock().unwrap();
        f(&mut s);
        s.rev += 1;
        s.json().to_string()
    };
    let _ = ENGINE.tx.send(msg);
}

pub fn command(action: &str, rev: Option<u64>) -> Result<(), &'static str> {
    let s = ENGINE.state.lock().unwrap().clone();
    let step = matches!(action, "next" | "prev");
    if step && rev.is_some_and(|r| r != s.rev) {
        return Err("stale");
    }
    match action {
        "next" if s.index + 1 < SLIDES.len() => change(|s| { s.index += 1; s.black = false }),
        "prev" if s.index > 0 => change(|s| { s.index -= 1; s.black = false }),
        "black" => change(|s| s.black = !s.black),
        "first" => change(|s| { s.index = 0; s.black = false }),
        "next" | "prev" => return Err("end"),
        _ => return Err("unknown"),
    }
    Ok(())
}

async fn client(mut ws: WebSocket) {
    let Some(Ok(Message::Text(first))) = ws.recv().await else { return };
    let Ok(hello) = serde_json::from_str::<Value>(&first) else { return };
    let id = hello["device_id"].clone();
    let mut rx = ENGINE.tx.subscribe();
    change(|s| s.clients.push(hello.clone()));
    let (mut out, mut inp) = ws.split();
    let welcome = json!({"type":"welcome","v":1,"name":"PC di prova","state":ENGINE.state.lock().unwrap().json()});
    if out.send(Message::Text(welcome.to_string().into())).await.is_ok() {
        loop {
            tokio::select! {
                m = rx.recv() => match m {
                    Ok(t) => if out.send(Message::Text(t.into())).await.is_err() { break },
                    Err(broadcast::error::RecvError::Lagged(_)) => continue,
                    Err(_) => break,
                },
                m = inp.next() => {
                    let Some(Ok(m)) = m else { break };
                    let Message::Text(t) = m else { continue };
                    let Ok(v) = serde_json::from_str::<Value>(&t) else { continue };
                    let reply = match v["type"].as_str() {
                        Some("command") => {
                            let r = command(v["action"].as_str().unwrap_or(""), v["rev"].as_u64());
                            json!({"type":"result","id":v["id"],"ok":r.is_ok(),"error":r.err()})
                        }
                        Some("ping") => json!({"type":"pong","t":v["t"]}),
                        Some("ack") => { let _ = ENGINE.tx.send(t.to_string()); continue }
                        _ => continue,
                    };
                    if out.send(Message::Text(reply.to_string().into())).await.is_err() { break }
                }
            }
        }
    }
    change(|s| s.clients.retain(|c| c["device_id"] != id));
}

/// L'indirizzo della scheda usata per uscire: non manda nessun pacchetto.
pub fn best_ip() -> Option<IpAddr> {
    let s = UdpSocket::bind("0.0.0.0:0").ok()?;
    s.connect("192.0.2.1:9").ok()?;
    s.local_addr().ok().map(|a| a.ip())
}

pub fn start(lan: bool) -> Result<u16, String> {
    let host = if lan { "0.0.0.0" } else { "127.0.0.1" };
    let (listener, port) = RT.block_on(async {
        for port in 47470..47480u16 {
            if let Ok(l) = tokio::net::TcpListener::bind((host, port)).await {
                return Ok((l, port));
            }
        }
        Err("nessuna porta libera".to_string())
    })?;
    RT.spawn(async move {
        let app = Router::new().route("/ws", get(|u: WebSocketUpgrade| async { u.on_upgrade(client) }));
        let _ = axum::serve(listener, app).await;
    });
    if lan {
        advertise(port).map_err(|e| e.to_string())?;
    }
    Ok(port)
}

fn advertise(port: u16) -> Result<(), mdns_sd::Error> {
    static MDNS: Mutex<Option<mdns_sd::ServiceDaemon>> = Mutex::new(None);
    let ip = best_ip().map(|i| i.to_string()).unwrap_or_default();
    let daemon = mdns_sd::ServiceDaemon::new()?;
    let info = mdns_sd::ServiceInfo::new(
        "_defpresenter._tcp.local.",
        "PC di prova",
        "defpresenter-prova.local.",
        ip.as_str(),
        port,
        &[("v", "1")][..],
    )?;
    daemon.register(info)?;
    *MDNS.lock().unwrap() = Some(daemon);
    Ok(())
}
