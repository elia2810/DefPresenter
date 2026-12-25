//! I messaggi scambiati, uguali a quelli in `fixtures/protocol`.

use presenter_core::{Item, Slide, State};
use serde::{Deserialize, Serialize};

/// Cresce quando un messaggio cambia in modo non compatibile.
pub const VERSION: u32 = 1;

/// Dal client al PC.
#[derive(Debug, Clone, PartialEq, Eq, Deserialize)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum ClientMessage {
    /// Sempre il primo.
    Hello {
        v: u32,
        device_id: String,
        #[serde(default)]
        name: String,
        /// `phone`, `tablet` o `projector`.
        #[serde(default)]
        form: String,
    },
    /// Chiede di cambiare ciò che è in proiezione. Serve un permesso, che per
    /// ora nessuno può avere: il resto del messaggio si legge dalla fase 7.
    Command { id: u64 },
    /// Chiede dei dati. Vale lo stesso dei comandi.
    Query { id: u64 },
    /// Da una versione più nuova: si ignora.
    #[serde(other)]
    Unknown,
}

/// Dal PC al client.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum ServerMessage {
    /// Risposta a `hello`, con lo stato attuale.
    Welcome { v: u32, role: Role, state: StateMessage },
    /// A ogni cambio.
    State(StateMessage),
    Result {
        id: u64,
        ok: bool,
        #[serde(skip_serializing_if = "Option::is_none")]
        error: Option<ErrorCode>,
    },
    /// Il collegamento non può continuare. Subito dopo si chiude.
    Error { error: ErrorCode, v: u32 },
}

impl ServerMessage {
    pub fn to_json(&self) -> String {
        serde_json::to_string(self).expect("solo testi e numeri")
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Role {
    /// Vede cosa è in proiezione e basta.
    Viewer,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum ErrorCode {
    /// Manca il permesso.
    Forbidden,
    /// Versioni del protocollo diverse: una delle due app va aggiornata.
    Version,
    /// Il primo messaggio non era `hello`.
    HelloExpected,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct StateMessage {
    pub rev: u64,
    pub black: bool,
    pub live: Option<LiveMessage>,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct LiveMessage {
    /// Manca se nel frattempo è stato eliminato dalla libreria.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub kind: Option<Kind>,
    pub title: String,
    pub subtitle: String,
    pub slides: Vec<SlideMessage>,
    pub index: usize,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Kind {
    Song,
    Chapter,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct SlideMessage {
    pub label: String,
    pub text: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub reference: Option<String>,
}

impl From<&State> for StateMessage {
    fn from(state: &State) -> Self {
        Self {
            rev: state.rev,
            black: state.black,
            live: state.live.as_ref().map(|live| LiveMessage {
                kind: live.item.map(|item| match item {
                    Item::Song { .. } => Kind::Song,
                    Item::Chapter { .. } => Kind::Chapter,
                }),
                title: live.title.clone(),
                subtitle: live.subtitle.clone(),
                slides: live.slides.iter().map(SlideMessage::from).collect(),
                index: live.index,
            }),
        }
    }
}

impl From<&Slide> for SlideMessage {
    fn from(slide: &Slide) -> Self {
        Self {
            label: slide.label.clone(),
            text: slide.text.clone(),
            reference: slide.reference.clone(),
        }
    }
}
