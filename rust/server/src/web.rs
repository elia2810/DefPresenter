//! Le pagine web con le slide, per esempio per la diretta con OBS.
//!
//! La pagina non disegna nulla: riceve le immagini già fatte dall'app, così le
//! parole vanno a capo come sul proiettore. Chi la apre guarda e basta. L'indirizzo
//! contiene una chiave che non si può indovinare: senza, non c'è niente da vedere.

use std::collections::BTreeMap;
use std::sync::mpsc::{Receiver, Sender, channel};
use std::sync::{Mutex, MutexGuard, PoisonError};
use std::time::Duration;

use axum::body::Bytes;
use axum::extract::ws::{Message, WebSocket};
use axum::http::{HeaderMap, StatusCode, header};
use axum::response::{IntoResponse, Response};
use futures_util::StreamExt;
use tokio::sync::watch;
use tokio::time::interval;

const PAGE: &str = include_str!("live.html");
/// Un browser andato via senza salutare si scopre solo scrivendogli.
const PING_EVERY: Duration = Duration::from_secs(10);

/// Le pagine aperte, viste dalle impostazioni.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct WebState {
    /// La porta delle pagine su questo PC. `None` se non se ne è trovata una.
    pub port: Option<u16>,
    /// Quanti stanno guardando ogni pagina, data la sua chiave.
    pub viewers: BTreeMap<String, u32>,
}

#[derive(Default)]
pub struct Web {
    inner: Mutex<Inner>,
}

#[derive(Default)]
struct Inner {
    port: Option<u16>,
    pages: BTreeMap<String, Page>,
    listeners: Vec<Sender<WebState>>,
}

struct Page {
    /// L'ultima immagine, in PNG. Vuota finché non ne arriva una.
    frame: watch::Sender<Bytes>,
    viewers: u32,
}

impl Web {
    fn lock(&self) -> MutexGuard<'_, Inner> {
        self.inner.lock().unwrap_or_else(PoisonError::into_inner)
    }

    pub fn set_port(&self, port: Option<u16>) {
        let mut inner = self.lock();
        inner.port = port;
        inner.publish();
    }

    /// Le pagine che esistono. Quelle tolte si chiudono anche per chi le sta
    /// guardando.
    pub fn set_pages(&self, keys: &[String]) {
        let mut inner = self.lock();
        inner.pages.retain(|key, _| keys.contains(key));
        for key in keys {
            inner
                .pages
                .entry(key.clone())
                .or_insert_with(|| Page { frame: watch::Sender::new(Bytes::new()), viewers: 0 });
        }
        inner.publish();
    }

    pub fn show(&self, key: &str, png: Vec<u8>) {
        if let Some(page) = self.lock().pages.get(key) {
            page.frame.send_replace(png.into());
        }
    }

    /// Riceve subito lo stato attuale, poi ogni cambio.
    pub fn subscribe(&self) -> Receiver<WebState> {
        let (sender, receiver) = channel();
        let mut inner = self.lock();
        let _ = sender.send(inner.state());
        inner.listeners.push(sender);
        receiver
    }

    /// La pagina, o niente se la chiave non è giusta.
    pub fn page(&self, key: &str) -> Response {
        if !self.lock().pages.contains_key(key) {
            return StatusCode::NOT_FOUND.into_response();
        }
        let headers = [
            (header::CONTENT_TYPE, "text/html; charset=utf-8"),
            (header::CACHE_CONTROL, "no-store"),
            (header::REFERRER_POLICY, "no-referrer"),
            (
                header::CONTENT_SECURITY_POLICY,
                "default-src 'none'; img-src blob:; style-src 'unsafe-inline'; \
                 script-src 'unsafe-inline'; connect-src 'self' ws:",
            ),
        ];
        (headers, PAGE).into_response()
    }

    /// Vero se questa pagina può ricevere le immagini: la chiave è giusta e la
    /// richiesta viene dalla pagina stessa, non da un altro sito.
    pub fn accepts(&self, key: &str, headers: &HeaderMap) -> bool {
        let text = |name| headers.get(name).and_then(|value| value.to_str().ok());
        let own = match (text(header::ORIGIN), text(header::HOST)) {
            (Some(origin), Some(host)) => origin.strip_prefix("http://") == Some(host),
            // Non è un browser.
            (None, _) => true,
            _ => false,
        };
        own && self.lock().pages.contains_key(key)
    }

    /// Manda le immagini finché la pagina resta aperta.
    pub async fn serve(&self, key: &str, mut socket: WebSocket) {
        let Some(mut frames) = self.enter(key) else { return };
        // Quella di adesso conta come nuova.
        frames.mark_changed();
        let mut ping = interval(PING_EVERY);
        loop {
            let message = tokio::select! {
                changed = frames.changed() => {
                    // La pagina è stata tolta.
                    if changed.is_err() {
                        break;
                    }
                    let frame = frames.borrow_and_update().clone();
                    if frame.is_empty() {
                        continue;
                    }
                    Message::Binary(frame)
                }
                _ = ping.tick() => Message::Ping(Bytes::new()),
                message = socket.next() => match message {
                    Some(Ok(Message::Close(_)) | Err(_)) | None => break,
                    Some(Ok(_)) => continue,
                }
            };
            if socket.send(message).await.is_err() {
                break;
            }
        }
        self.leave(key);
    }

    fn enter(&self, key: &str) -> Option<watch::Receiver<Bytes>> {
        let mut inner = self.lock();
        let page = inner.pages.get_mut(key)?;
        page.viewers += 1;
        let frames = page.frame.subscribe();
        inner.publish();
        Some(frames)
    }

    fn leave(&self, key: &str) {
        let mut inner = self.lock();
        if let Some(page) = inner.pages.get_mut(key) {
            page.viewers = page.viewers.saturating_sub(1);
            inner.publish();
        }
    }
}

impl Inner {
    fn state(&self) -> WebState {
        let viewers = self.pages.iter().map(|(key, page)| (key.clone(), page.viewers)).collect();
        WebState { port: self.port, viewers }
    }

    fn publish(&mut self) {
        let state = self.state();
        self.listeners.retain(|l| l.send(state.clone()).is_ok());
    }
}
