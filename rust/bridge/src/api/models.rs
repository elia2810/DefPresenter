use flutter_rust_bridge::frb;
use presenter_core::{self as core, Item};

/// Una riga dell'elenco dei canti.
pub struct SongItem {
    pub id: i64,
    pub title: String,
    pub author: String,
    /// Gli id delle sue categorie.
    pub categories: Vec<i32>,
}

pub struct CategoryItem {
    pub id: i64,
    pub name: String,
    /// Un numero da 0 in su. La tinta la sceglie l'interfaccia.
    pub color: u32,
    pub song_count: u32,
    /// L'id del suo tema, se ne ha uno.
    pub theme: Option<String>,
}

pub struct SongDetails {
    pub id: i64,
    pub title: String,
    pub author: String,
    /// Il testo intero, com'è scritto.
    pub text: String,
    pub slides: Vec<SlideData>,
    /// Gli id delle sue categorie.
    pub categories: Vec<i32>,
    /// L'id del tema scelto per lui, se ne ha uno.
    pub own_theme: Option<String>,
    /// L'id di quello con cui si proietta, suo o di una categoria. `None` se
    /// vale il tema dei canti.
    pub theme: Option<String>,
    /// L'aspetto fatto apposta per lui.
    pub look: Option<String>,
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
    /// L'id del tema del canto o di una sua categoria. `None` se vale quello dei
    /// canti o della Bibbia.
    pub theme: Option<String>,
    /// L'aspetto fatto apposta per il canto.
    pub look: Option<String>,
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

/// Dove si trova la finestra di un output.
pub enum ProjectorStatus {
    /// Nessuno schermo scelto, o output spento.
    Off,
    Opening,
    Showing,
    /// Lo schermo scelto non è collegato.
    Disconnected,
    /// Sullo schermo scelto c'è la regia.
    OnControlScreen,
    /// Il motivo è in `OutputState::problem`.
    Failed,
}

pub struct ProjectorState {
    /// Da sinistra a destra.
    pub screens: Vec<ScreenItem>,
    /// Gli output accesi.
    pub outputs: Vec<OutputState>,
}

pub struct OutputState {
    pub id: String,
    pub status: ProjectorStatus,
    pub problem: Option<String>,
}

/// Le pagine web con le slide.
pub struct WebPages {
    /// La porta su questo PC. `None` se non se ne è trovata una libera.
    pub port: Option<u16>,
    /// Quanti stanno guardando ogni pagina, data la sua chiave.
    pub viewers: std::collections::HashMap<String, u32>,
}

#[frb(ignore)]
pub(crate) fn web(state: presenter_server::WebState) -> WebPages {
    WebPages { port: state.port, viewers: state.viewers.into_iter().collect() }
}

/// Le slide in rete con NDI.
pub struct NdiStatus {
    /// NDI è installato su questo PC.
    pub installed: bool,
    /// Quanti guardano ogni output acceso, dato il suo id. Uno che non è
    /// partito non c'è.
    pub viewers: std::collections::HashMap<String, u32>,
}

#[frb(ignore)]
pub(crate) fn ndi(state: presenter_ndi::State) -> NdiStatus {
    NdiStatus { installed: state.installed, viewers: state.viewers.into_iter().collect() }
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
pub(crate) fn song(song: core::SongSummary, categories: &[i64]) -> SongItem {
    SongItem { id: song.id, title: song.title, author: song.author, categories: ids(categories) }
}

/// In Dart un elenco di `i64` è un tipo scomodo. Le categorie sono poche.
#[frb(ignore)]
pub(crate) fn ids(ids: &[i64]) -> Vec<i32> {
    ids.iter().map(|&id| id as i32).collect()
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
                theme: live.theme.clone(),
                look: live.look.clone(),
            }
        }),
    }
}

#[frb(ignore)]
pub(crate) fn projector(state: presenter_projector::State) -> ProjectorState {
    use presenter_projector::Status;
    let output = |(id, status)| {
        let (status, problem) = match status {
            Status::Opening => (ProjectorStatus::Opening, None),
            Status::Showing => (ProjectorStatus::Showing, None),
            Status::Disconnected => (ProjectorStatus::Disconnected, None),
            Status::OnControlScreen => (ProjectorStatus::OnControlScreen, None),
            Status::Failed(problem) => (ProjectorStatus::Failed, Some(problem)),
        };
        OutputState { id, status, problem }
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
        outputs: state.outputs.into_iter().map(output).collect(),
    }
}

/// Una scheda di rete collegata.
pub struct NetworkItem {
    /// Resta lo stesso anche se l'indirizzo cambia.
    pub id: String,
    /// "Wi-Fi", "Cavo di rete" oppure il nome dato da Windows.
    pub name: String,
    pub address: String,
}

/// Un telefono collegato, o che può comandare quando si collega.
pub struct DeviceItem {
    pub id: String,
    pub name: String,
    pub tablet: bool,
    pub can_command: bool,
    pub connected: bool,
    /// Adesso fa vedere le slide a tutto schermo.
    pub mirroring: bool,
}

/// Perché Windows non lascia passare i telefoni.
pub enum BlockedReason {
    PublicNetwork,
    Firewall,
}

/// Il collegamento dei telefoni.
pub struct RemoteState {
    pub enabled: bool,
    /// Le sei cifre per comandare.
    pub code: String,
    /// La migliore per prima.
    pub networks: Vec<NetworkItem>,
    /// Quella nel QR.
    pub network_id: Option<String>,
    /// La porta su cui si ascolta.
    pub port: Option<u16>,
    /// Il QR, una riga dopo l'altra: `true` dove è scuro. Vuoto se non c'è.
    pub qr: Vec<bool>,
    /// Perché il collegamento non parte.
    pub problem: Option<String>,
    pub blocked: Option<BlockedReason>,
    /// Prima chi è collegato.
    pub devices: Vec<DeviceItem>,
}

#[frb(ignore)]
pub(crate) fn remote(state: presenter_server::RemoteState) -> RemoteState {
    use presenter_server::Blocked;
    RemoteState {
        enabled: state.enabled,
        code: state.code,
        networks: state
            .networks
            .into_iter()
            .map(|n| NetworkItem { id: n.id, name: n.name, address: n.address.to_string() })
            .collect(),
        network_id: state.network,
        port: state.port,
        qr: state.qr.map(|qr| qr.dark).unwrap_or_default(),
        problem: state.problem,
        blocked: state.blocked.map(|b| match b {
            Blocked::PublicNetwork => BlockedReason::PublicNetwork,
            Blocked::Firewall => BlockedReason::Firewall,
        }),
        devices: state
            .devices
            .into_iter()
            .map(|d| DeviceItem {
                id: d.id,
                name: d.name,
                tablet: d.tablet,
                can_command: d.can_command,
                connected: d.connected,
                mirroring: d.mirroring,
            })
            .collect(),
    }
}
