use flutter_rust_bridge::frb;
use presenter_core::{self as core, Item};

/// Una riga dell'elenco dei canti.
pub struct SongItem {
    pub id: i64,
    pub title: String,
    pub author: String,
}

pub struct SongDetails {
    pub id: i64,
    pub title: String,
    pub author: String,
    /// Il testo intero, com'è scritto.
    pub text: String,
    pub slides: Vec<SlideData>,
}

pub struct SlideData {
    pub label: String,
    pub text: String,
    /// Per i versetti, per esempio "Giovanni 3:16".
    pub reference: Option<String>,
}

pub struct BibleItem {
    pub id: i64,
    pub name: String,
    pub abbreviation: String,
    pub language: String,
    pub book_count: u32,
}

/// Stessi nomi e stesso ordine dei gruppi della base grafica.
pub enum BookGroupKind {
    Pentateuch,
    History,
    Poetry,
    MajorProphets,
    MinorProphets,
    GospelsAndActs,
    Paul,
    OtherLetters,
}

pub struct BookItem {
    pub id: i64,
    /// Codice standard, vuoto se il libro non è stato riconosciuto.
    pub code: String,
    pub name: String,
    pub abbreviation: String,
    pub group: Option<BookGroupKind>,
    pub chapters: Vec<i32>,
}

pub struct ChapterDetails {
    pub book_id: i64,
    pub number: u32,
    /// Per esempio "Giovanni 3".
    pub title: String,
    pub slides: Vec<SlideData>,
}

/// Cosa è in proiezione, visto dall'app.
pub struct ProjectionState {
    pub rev: i64,
    pub black: bool,
    pub live: Option<LiveContent>,
}

pub struct LiveContent {
    /// C'è `song_id`, oppure `book_id` con `chapter`. Nessuno dei due se
    /// intanto è stato eliminato dalla libreria.
    pub song_id: Option<i64>,
    pub book_id: Option<i64>,
    pub chapter: Option<u32>,
    pub title: String,
    pub subtitle: String,
    pub slides: Vec<SlideData>,
    pub index: u32,
}

/// Uno schermo collegato al PC.
pub struct ScreenItem {
    /// Resta lo stesso dopo un riavvio.
    pub id: String,
    /// Quello del produttore. Può mancare.
    pub name: String,
    pub width: i32,
    pub height: i32,
    /// Qui c'è la finestra della regia.
    pub control: bool,
}

/// Dove si trova la finestra del proiettore.
pub enum ProjectorStatus {
    /// Nessuno schermo scelto, o proiettore spento.
    Off,
    Opening,
    Showing,
    /// Lo schermo scelto non è collegato.
    Disconnected,
    /// Sullo schermo scelto c'è la regia.
    OnControlScreen,
    /// Il motivo è in `ProjectorState::problem`.
    Failed,
}

pub struct ProjectorState {
    /// Da sinistra a destra.
    pub screens: Vec<ScreenItem>,
    pub status: ProjectorStatus,
    pub problem: Option<String>,
}

/// Com'è andato un comando. Solo `Done` cambia qualcosa.
pub enum CommandOutcome {
    Done,
    /// Qualcun altro è arrivato prima.
    Stale,
    NothingLive,
    AtStart,
    AtEnd,
    /// La slide o il canto non esiste più.
    Missing,
}

#[frb(ignore)]
pub(crate) fn slides(slides: &[core::Slide]) -> Vec<SlideData> {
    slides
        .iter()
        .map(|s| SlideData {
            label: s.label.clone(),
            text: s.text.clone(),
            reference: s.reference.clone(),
        })
        .collect()
}

#[frb(ignore)]
pub(crate) fn group(group: core::BookGroup) -> BookGroupKind {
    match group {
        core::BookGroup::Pentateuch => BookGroupKind::Pentateuch,
        core::BookGroup::History => BookGroupKind::History,
        core::BookGroup::Poetry => BookGroupKind::Poetry,
        core::BookGroup::MajorProphets => BookGroupKind::MajorProphets,
        core::BookGroup::MinorProphets => BookGroupKind::MinorProphets,
        core::BookGroup::GospelsAndActs => BookGroupKind::GospelsAndActs,
        core::BookGroup::Paul => BookGroupKind::Paul,
        core::BookGroup::OtherLetters => BookGroupKind::OtherLetters,
    }
}

#[frb(ignore)]
pub(crate) fn bible(b: core::Bible) -> BibleItem {
    BibleItem {
        id: b.id,
        name: b.name,
        abbreviation: b.abbreviation,
        language: b.language,
        book_count: b.book_count,
    }
}

#[frb(ignore)]
pub(crate) fn state(state: &core::State) -> ProjectionState {
    ProjectionState {
        rev: state.rev as i64,
        black: state.black,
        live: state.live.as_ref().map(|live| {
            let (song_id, book_id, chapter) = match live.item {
                Some(Item::Song { song_id }) => (Some(song_id), None, None),
                Some(Item::Chapter { book_id, chapter }) => (None, Some(book_id), Some(chapter)),
                None => (None, None, None),
            };
            LiveContent {
                song_id,
                book_id,
                chapter,
                title: live.title.clone(),
                subtitle: live.subtitle.clone(),
                slides: slides(&live.slides),
                index: live.index as u32,
            }
        }),
    }
}

#[frb(ignore)]
pub(crate) fn projector(state: presenter_projector::State) -> ProjectorState {
    use presenter_projector::Status;
    let (status, problem) = match state.status {
        Status::Off => (ProjectorStatus::Off, None),
        Status::Opening => (ProjectorStatus::Opening, None),
        Status::Showing => (ProjectorStatus::Showing, None),
        Status::Disconnected => (ProjectorStatus::Disconnected, None),
        Status::OnControlScreen => (ProjectorStatus::OnControlScreen, None),
        Status::Failed(problem) => (ProjectorStatus::Failed, Some(problem)),
    };
    ProjectorState {
        screens: state
            .screens
            .into_iter()
            .map(|s| ScreenItem {
                id: s.id,
                name: s.name,
                width: s.width,
                height: s.height,
                control: s.control,
            })
            .collect(),
        status,
        problem,
    }
}
