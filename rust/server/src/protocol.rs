//! I messaggi scambiati, uguali a quelli in `fixtures/protocol`.

use presenter_core::{
    Action, Bible, BibleBook, Chapter, Item, Live, Look, Slide, Song, SongSummary, State,
};
use serde::{Deserialize, Serialize};
use serde_json::Value;

use crate::media::is_name;

/// Cresce quando un messaggio cambia in modo non compatibile.
pub const VERSION: u32 = 1;

/// Dal client al PC.
#[derive(Debug, Clone, PartialEq, Eq, Deserialize)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum ClientMessage {
    /// Sempre il primo.
    Hello(Hello),
    /// Il codice a sei cifre letto sul PC.
    ClaimControl { id: u64, code: String },
    /// Cambia ciò che è in proiezione. Serve il permesso.
    Command {
        id: u64,
        /// Lo stato che si vedeva quando si è premuto.
        #[serde(default)]
        rev: Option<u64>,
        #[serde(flatten)]
        action: ActionMessage,
    },
    /// Chiede dei dati. Serve il permesso.
    Query {
        id: u64,
        #[serde(flatten)]
        query: QueryMessage,
    },
    /// Da una versione più nuova: si ignora.
    #[serde(other)]
    Unknown,
}

#[derive(Debug, Clone, PartialEq, Eq, Deserialize)]
pub struct Hello {
    pub v: u32,
    pub device_id: String,
    #[serde(default)]
    pub name: String,
    /// `phone`, `tablet` o `projector`.
    #[serde(default)]
    pub form: String,
    /// Ricevuto dopo il codice giusto. Senza, si può solo guardare.
    #[serde(default)]
    pub token: Option<String>,
}

#[derive(Debug, Clone, PartialEq, Eq, Deserialize)]
#[serde(tag = "action", rename_all = "snake_case")]
pub enum ActionMessage {
    Show {
        item: ItemMessage,
        #[serde(default)]
        index: usize,
    },
    Next,
    Prev,
    Goto {
        index: usize,
    },
    Black {
        on: bool,
    },
    Clear,
}

impl From<ActionMessage> for Action {
    fn from(action: ActionMessage) -> Self {
        match action {
            ActionMessage::Show { item, index } => Self::Show { item: item.into(), index },
            ActionMessage::Next => Self::Next,
            ActionMessage::Prev => Self::Previous,
            ActionMessage::Goto { index } => Self::GoTo(index),
            ActionMessage::Black { on } => Self::Black(on),
            ActionMessage::Clear => Self::Clear,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Deserialize)]
#[serde(tag = "what", rename_all = "snake_case")]
pub enum QueryMessage {
    /// Con un testo vuoto arrivano tutti, in ordine alfabetico.
    Songs {
        #[serde(default)]
        text: String,
    },
    Song {
        song_id: i64,
    },
    Bibles,
    /// Senza `bible_id` vale quella in uso sul PC.
    Books {
        #[serde(default)]
        bible_id: Option<i64>,
    },
    Chapter {
        book_id: i64,
        chapter: u32,
    },
}

/// Ciò che si può proiettare: `{"kind":"song","song_id":12}`.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum ItemMessage {
    Song { song_id: i64 },
    Chapter { book_id: i64, chapter: u32 },
}

impl From<ItemMessage> for Item {
    fn from(item: ItemMessage) -> Self {
        match item {
            ItemMessage::Song { song_id } => Self::Song { song_id },
            ItemMessage::Chapter { book_id, chapter } => Self::Chapter { book_id, chapter },
        }
    }
}

impl From<Item> for ItemMessage {
    fn from(item: Item) -> Self {
        match item {
            Item::Song { song_id } => Self::Song { song_id },
            Item::Chapter { book_id, chapter } => Self::Chapter { book_id, chapter },
        }
    }
}

/// Dal PC al client.
#[derive(Debug, Clone, PartialEq, Serialize)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum ServerMessage {
    /// Risposta a `hello`, con lo stato attuale.
    Welcome {
        v: u32,
        /// Resta lo stesso anche se cambiano nome e indirizzo.
        server_id: String,
        name: String,
        role: Role,
        state: StateMessage,
    },
    /// A ogni cambio.
    State(StateMessage),
    /// Il permesso è cambiato.
    Role {
        role: Role,
        /// Da conservare e ripresentare in `hello`. Arriva una volta sola.
        #[serde(skip_serializing_if = "Option::is_none")]
        token: Option<String>,
    },
    Result {
        id: u64,
        ok: bool,
        #[serde(skip_serializing_if = "Option::is_none")]
        data: Option<Value>,
        #[serde(skip_serializing_if = "Option::is_none")]
        error: Option<ErrorCode>,
        /// Dopo un codice sbagliato, quanti se ne possono ancora provare in
        /// questo minuto.
        #[serde(skip_serializing_if = "Option::is_none")]
        attempts_left: Option<usize>,
    },
    /// Sul PC sono cambiati canti o Bibbie: chi mostra degli elenchi li
    /// richieda. Arriva solo a chi può cercare.
    LibraryChanged,
    /// Il collegamento non può continuare. Subito dopo si chiude.
    Error { error: ErrorCode, v: u32 },
}

impl ServerMessage {
    pub fn to_json(&self) -> String {
        serde_json::to_string(self).expect("solo testi e numeri")
    }

    pub fn result(id: u64, result: Result<Option<Value>, ErrorCode>) -> Self {
        match result {
            Ok(data) => Self::Result { id, ok: true, data, error: None, attempts_left: None },
            Err(error) => {
                Self::Result { id, ok: false, data: None, error: Some(error), attempts_left: None }
            }
        }
    }

    /// La risposta a un codice sbagliato, o di troppo.
    pub fn wrong_code(id: u64, error: ErrorCode, left: usize) -> Self {
        let (error, attempts_left) = (Some(error), Some(left));
        Self::Result { id, ok: false, data: None, error, attempts_left }
    }

    pub fn refusal(error: ErrorCode) -> Self {
        Self::Error { error, v: VERSION }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Role {
    /// Vede cosa è in proiezione e basta.
    Viewer,
    /// Può comandare e cercare nella libreria.
    Controller,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum ErrorCode {
    // Il collegamento si chiude.
    /// Versioni del protocollo diverse: una delle due app va aggiornata.
    Version,
    /// Il primo messaggio non era `hello`, o era incompleto.
    HelloExpected,
    /// Scollegato da chi sta al PC.
    Removed,
    /// Troppi dispositivi collegati.
    Full,

    // La richiesta non ha effetto.
    /// Manca il permesso.
    Forbidden,
    WrongCode,
    /// Bisogna aspettare un minuto.
    TooManyAttempts,
    /// Qualcun altro è arrivato prima.
    Stale,
    NothingLive,
    AtStart,
    AtEnd,
    /// Il canto, il libro o la slide non esiste più.
    NotFound,
    /// La richiesta non si capisce.
    BadRequest,
    Internal,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct StateMessage {
    pub rev: u64,
    pub black: bool,
    pub live: Option<LiveMessage>,
    /// Il tema di ciò che è in proiezione. Manca se è quello solito.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub style: Option<Box<Value>>,
    /// Cosa mostrare quando non c'è niente in proiezione. Manca se è il solito.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub idle: Option<Box<Value>>,
    /// I file degli sfondi in uso, anche quelli che non si vedono ora: chi
    /// rispecchia il proiettore li scarica prima che servano.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub media: Vec<String>,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct LiveMessage {
    /// Manca se nel frattempo è stato eliminato dalla libreria.
    #[serde(flatten)]
    pub item: Option<ItemMessage>,
    pub title: String,
    pub subtitle: String,
    pub slides: Vec<SlideMessage>,
    pub index: usize,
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
                item: live.item.map(ItemMessage::from),
                title: live.title.clone(),
                subtitle: live.subtitle.clone(),
                slides: slides(&live.slides),
                index: live.index,
            }),
            style: state.live.as_ref().and_then(|live| theme(&state.look, live)),
            idle: state.look.idle.as_deref().and_then(object),
            media: media(&state.look),
        }
    }
}

/// Il tema che vale finché non se ne sceglie un altro: lo stesso id sta in
/// `packages/presenter_ui`.
const USUAL_THEME: &str = "classico";

/// Il tema del canto, se c'è ancora, altrimenti quello dei canti o della
/// Bibbia. Si guarda la slide e non l'`item`, che manca se è stato eliminato
/// dalla libreria.
fn theme(look: &Look, live: &Live) -> Option<Box<Value>> {
    let usual = if live.slide().reference.is_some() { &look.bible } else { &look.songs };
    let own = live.theme.as_deref().and_then(|id| theme_with(look, id));
    own.or_else(|| chosen_theme(look, usual))
}

fn chosen_theme(look: &Look, id: &Option<String>) -> Option<Box<Value>> {
    theme_with(look, id.as_deref().unwrap_or(USUAL_THEME))
}

fn theme_with(look: &Look, id: &str) -> Option<Box<Value>> {
    let themes: Vec<Value> = serde_json::from_str(look.themes.as_deref()?).ok()?;
    themes.into_iter().find(|t| t.is_object() && t["id"] == id).map(Box::new)
}

/// I file di cui ha bisogno chi disegna lo schermo.
fn media(look: &Look) -> Vec<String> {
    let mut names = Vec::new();
    let mut add = |name: &Value| {
        if let Some(name) = name.as_str()
            && is_name(name)
            && !names.iter().any(|n| n == name)
        {
            names.push(name.to_owned());
        }
    };
    // Lo sfondo sta in un campo che si chiama come il suo genere.
    let file = |look: &Value, field: &str| match look[field].as_str() {
        Some(kind @ ("image" | "video")) => look[kind].clone(),
        _ => Value::Null,
    };
    if let Some(idle) = look.idle.as_deref().and_then(object) {
        add(&file(&idle, "kind"));
    }
    let usual = [&look.songs, &look.bible].map(|id| chosen_theme(look, id));
    let used = look.used.iter().map(|id| theme_with(look, id));
    for theme in usual.into_iter().chain(used).flatten() {
        add(&file(&theme, "background"));
        for element in theme["elements"].as_array().into_iter().flatten() {
            add(&element["image"]);
        }
    }
    names
}

/// Ciò che non è un oggetto JSON vale come se non ci fosse.
fn object(text: &str) -> Option<Box<Value>> {
    serde_json::from_str(text).ok().filter(Value::is_object).map(Box::new)
}

fn slides(slides: &[Slide]) -> Vec<SlideMessage> {
    slides
        .iter()
        .map(|s| SlideMessage {
            label: s.label.clone(),
            text: s.text.clone(),
            reference: s.reference.clone(),
        })
        .collect()
}

/// Una riga dell'elenco dei canti.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct SongMessage {
    pub id: i64,
    pub title: String,
    pub author: String,
}

impl From<SongSummary> for SongMessage {
    fn from(song: SongSummary) -> Self {
        Self { id: song.id, title: song.title, author: song.author }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct SongDetailsMessage {
    pub id: i64,
    pub title: String,
    pub author: String,
    pub slides: Vec<SlideMessage>,
}

impl From<Song> for SongDetailsMessage {
    fn from(song: Song) -> Self {
        let slides = slides(&song.slides());
        Self { id: song.id, title: song.title, author: song.author, slides }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct BibleMessage {
    pub id: i64,
    pub name: String,
    pub abbreviation: String,
    /// È quella in uso sul PC.
    pub active: bool,
}

impl BibleMessage {
    pub fn new(bible: Bible, active: Option<i64>) -> Self {
        let active = active == Some(bible.id);
        Self { id: bible.id, name: bible.name, abbreviation: bible.abbreviation, active }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct BookMessage {
    pub id: i64,
    /// Codice standard, vuoto se il libro non è stato riconosciuto.
    pub code: String,
    pub name: String,
    pub abbreviation: String,
    /// Il gruppo, da cui viene il colore. `null` se non è stato riconosciuto.
    pub group: Option<&'static str>,
    pub chapters: Vec<u32>,
}

impl From<BibleBook> for BookMessage {
    fn from(book: BibleBook) -> Self {
        Self {
            id: book.id,
            code: book.code,
            name: book.name,
            abbreviation: book.abbreviation,
            group: book.group.map(|g| g.key()),
            chapters: book.chapters,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct ChapterMessage {
    pub book_id: i64,
    pub chapter: u32,
    /// Per esempio "Giovanni 3".
    pub title: String,
    pub slides: Vec<SlideMessage>,
}

impl ChapterMessage {
    pub fn new(book_id: i64, number: u32, chapter: &Chapter) -> Self {
        let slides = slides(&chapter.slides());
        Self { book_id, chapter: number, title: chapter.title(), slides }
    }
}
