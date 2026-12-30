use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::sync::Arc;
use std::time::Duration;

use flutter_rust_bridge::frb;
use presenter_core::{Action, CommandError, Engine, Error, Item, Library, SongDraft};
use presenter_ndi::{Frame, Ndi};
use presenter_projector::{Projector, Windows, show_numbers};
use presenter_server::{Options, Server};

use super::import::ImportJob;
use super::models::{self, *};
use crate::frb_generated::StreamSink;

/// Il motore: libreria, stato della proiezione e finestra del proiettore.
///
/// Gli errori sono frasi in italiano, pronte da mostrare.
#[frb(opaque)]
pub struct Presenter {
    engine: Arc<Engine>,
    /// Senza, la regia funziona lo stesso: si dice solo quando si vuole
    /// proiettare.
    projection: Result<Projection, String>,
    ndi: Ndi,
}

/// La finestra del proiettore e il server da cui prende le slide.
struct Projection {
    // In quest'ordine: prima si chiude la finestra, poi il server.
    projector: Projector,
    server: Server,
}

impl Projection {
    fn start(engine: &Arc<Engine>, folder: PathBuf) -> Result<Self, String> {
        let server = Server::start(engine.clone(), Options::default()).map_err(capitalized)?;
        let system = Windows::new(server.projector_port(), folder).map_err(capitalized)?;
        let projector = Projector::new(system).map_err(capitalized)?;
        Ok(Self { projector, server })
    }
}

impl Presenter {
    /// Apre la libreria in `path`, creandola vuota se non c'è.
    pub fn open(path: String) -> Result<Presenter, String> {
        let folder = Path::new(&path).parent().unwrap_or(Path::new("")).to_owned();
        let library = Library::open(path).map_err(message)?;
        let engine = Arc::new(Engine::new(library));
        let projection = Projection::start(&engine, folder);
        Ok(Presenter { engine, projection, ndi: Ndi::default() })
    }

    /// Gli schermi e la finestra del proiettore: lo stato attuale, poi ogni
    /// cambio.
    pub fn projector_states(&self, sink: StreamSink<ProjectorState>) {
        let Ok(projection) = &self.projection else { return };
        let updates = projection.projector.subscribe();
        std::thread::spawn(move || {
            for state in updates {
                if sink.add(models::projector(state)).is_err() {
                    break;
                }
            }
        });
    }

    /// Lo schermo di ogni output acceso, dato il suo id. Gli altri si chiudono.
    pub fn show_outputs(&self, screens: HashMap<String, String>) -> Result<(), String> {
        match &self.projection {
            Ok(projection) => projection.projector.show_on(screens.into_iter().collect()),
            // Se non si vuole proiettare non è un problema.
            Err(error) if !screens.is_empty() => return Err(error.clone()),
            Err(_) => {}
        }
        Ok(())
    }

    /// Le pagine web con le slide: lo stato attuale, poi ogni cambio.
    pub fn web_states(&self, sink: StreamSink<WebPages>) {
        let Ok(projection) = &self.projection else { return };
        let updates = projection.server.subscribe_web();
        std::thread::spawn(move || {
            for state in updates {
                if sink.add(models::web(state)).is_err() {
                    break;
                }
            }
        });
    }

    /// Le pagine web che esistono, date le chiavi nei loro indirizzi.
    pub fn set_web_pages(&self, keys: Vec<String>) -> Result<(), String> {
        match &self.projection {
            Ok(projection) => projection.server.set_web_pages(&keys),
            Err(error) if !keys.is_empty() => return Err(error.clone()),
            Err(_) => {}
        }
        Ok(())
    }

    /// Fa vedere un'immagine PNG a chi guarda una pagina web.
    pub fn show_on_web(&self, key: String, png: Vec<u8>) {
        if let Ok(projection) = &self.projection {
            projection.server.show_on_web(&key, png);
        }
    }

    /// Le slide in rete con NDI: lo stato attuale, poi ogni cambio.
    pub fn ndi_states(&self, sink: StreamSink<NdiStatus>) {
        let updates = self.ndi.subscribe();
        std::thread::spawn(move || {
            for state in updates {
                if sink.add(models::ndi(state)).is_err() {
                    break;
                }
            }
        });
    }

    /// Gli output NDI accesi: il nome in rete, dato il loro id.
    pub fn set_ndi_sources(&self, sources: HashMap<String, String>) {
        self.ndi.set_sources(sources.into_iter().collect());
    }

    /// Fa vedere un'immagine in NDI: rosso, verde, blu e trasparenza.
    pub fn show_on_ndi(&self, id: String, width: u32, height: u32, rgba: Vec<u8>) {
        if let Some(frame) = Frame::new(width, height, rgba) {
            self.ndi.show(&id, frame);
        }
    }

    /// Il collegamento dei telefoni: lo stato attuale, poi ogni cambio.
    pub fn remote_states(&self, sink: StreamSink<RemoteState>) {
        let Ok(projection) = &self.projection else { return };
        let updates = projection.server.subscribe();
        std::thread::spawn(move || {
            for state in updates {
                if sink.add(models::remote(state)).is_err() {
                    break;
                }
            }
        });
    }

    /// Accetta i telefoni sulla rete locale, oppure li scollega tutti.
    /// `network_id` è la rete da mettere nel QR, se scelta a mano.
    pub fn set_remote(&self, enabled: bool, network_id: Option<String>) -> Result<(), String> {
        match &self.projection {
            Ok(projection) => projection.server.set_remote(enabled, network_id),
            Err(error) if enabled => return Err(error.clone()),
            Err(_) => {}
        }
        Ok(())
    }

    /// Un altro codice. Chi ha già il permesso lo conserva.
    #[frb(sync)]
    pub fn new_remote_code(&self) {
        if let Ok(projection) = &self.projection {
            projection.server.new_code();
        }
    }

    /// Ricontrolla subito rete e firewall.
    #[frb(sync)]
    pub fn check_remote_again(&self) {
        if let Ok(projection) = &self.projection {
            projection.server.check_again();
        }
    }

    /// Dà o toglie a un telefono il permesso di comandare.
    pub fn set_device_permission(&self, id: String, can_command: bool) -> Result<(), String> {
        let projection = self.projection.as_ref().map_err(Clone::clone)?;
        projection.server.set_permission(&id, can_command).map_err(capitalized)
    }

    /// Scollega un telefono. Per comandare di nuovo gli servirà il codice.
    pub fn remove_device(&self, id: String) -> Result<(), String> {
        let projection = self.projection.as_ref().map_err(Clone::clone)?;
        projection.server.remove_device(&id).map_err(capitalized)
    }

    /// Fa comparire per poco un numero su ogni schermo.
    #[frb(sync)]
    pub fn show_screen_numbers(&self) {
        show_numbers(Duration::from_secs(4));
    }

    /// Lo stato della proiezione: quello attuale, poi ogni cambio.
    pub fn states(&self, sink: StreamSink<ProjectionState>) {
        let updates = self.engine.subscribe();
        // Un thread suo: aspetta per sempre e non deve occupare quelli comuni.
        std::thread::spawn(move || {
            for state in updates {
                if sink.add(models::state(&state)).is_err() {
                    break;
                }
            }
        });
    }

    /// I canti trovati, in tutta la libreria o in una categoria sola.
    pub fn search_songs(
        &self,
        query: String,
        category: Option<i64>,
    ) -> Result<Vec<SongItem>, String> {
        let songs = self.engine.library().list_songs(&query, category).map_err(message)?;
        Ok(songs.into_iter().map(|s| models::song(s.song, &s.categories)).collect())
    }

    pub fn categories(&self) -> Result<Vec<CategoryItem>, String> {
        let categories = self.engine.library().categories().map_err(message)?;
        Ok(categories
            .into_iter()
            .map(|c| CategoryItem {
                id: c.id,
                name: c.name,
                color: c.color,
                song_count: c.song_count,
                theme: c.theme,
            })
            .collect())
    }

    /// La categoria con questo nome, creandola se non c'è. Restituisce il suo
    /// id.
    pub fn add_category(&self, name: String) -> Result<i64, String> {
        self.engine.library().add_category(&name).map_err(message)
    }

    pub fn rename_category(&self, id: i64, name: String) -> Result<(), String> {
        self.engine.library().rename_category(id, &name).map_err(message)
    }

    /// I suoi canti restano in libreria.
    pub fn delete_category(&self, id: i64) -> Result<(), String> {
        self.engine.delete_category(id).map_err(message)
    }

    /// Mette i canti in una categoria, o li toglie.
    pub fn categorize(&self, id: i64, songs: Vec<i64>, inside: bool) -> Result<(), String> {
        self.engine.categorize(id, &songs, inside).map_err(message)
    }

    /// Dà un tema a questi canti. Senza, vale quello della categoria.
    pub fn set_song_theme(&self, songs: Vec<i64>, theme: Option<String>) -> Result<(), String> {
        self.engine.set_song_theme(&songs, theme.as_deref()).map_err(message)
    }

    /// Dà a un canto un aspetto fatto apposta. Senza, vale il suo tema.
    pub fn set_song_look(&self, song: i64, look: Option<String>) -> Result<(), String> {
        self.engine.set_song_look(song, look.as_deref()).map_err(message)
    }

    /// Gli aspetti fatti apposta per i canti.
    pub fn song_looks(&self) -> Result<Vec<String>, String> {
        self.engine.library().song_looks().map_err(message)
    }

    pub fn set_category_theme(&self, id: i64, theme: Option<String>) -> Result<(), String> {
        self.engine.set_category_theme(id, theme.as_deref()).map_err(message)
    }

    /// Il tema è stato eliminato: chi lo usava torna a quello solito.
    pub fn forget_theme(&self, theme: String) -> Result<(), String> {
        self.engine.forget_theme(&theme).map_err(message)
    }

    /// Quanti canti hanno scelto ogni tema.
    pub fn theme_uses(&self) -> Result<HashMap<String, u32>, String> {
        self.engine.library().theme_uses().map_err(message)
    }

    /// I canti in scaletta, in ordine.
    pub fn setlist(&self) -> Result<Vec<SongItem>, String> {
        let songs = self.engine.library().setlist().map_err(message)?;
        Ok(songs.into_iter().map(|s| models::song(s, &[])).collect())
    }

    /// Sostituisce tutta la scaletta.
    pub fn set_setlist(&self, songs: Vec<i64>) -> Result<(), String> {
        self.engine.library().set_setlist(&songs).map_err(message)
    }

    /// `None` se il canto non c'è più.
    pub fn song(&self, id: i64) -> Result<Option<SongDetails>, String> {
        let library = self.engine.library();
        let song = optional(library.song(id))?;
        let categories = library.categories_of(id).map_err(message)?;
        let theme = optional(library.theme_of(id))?.flatten();
        Ok(song.map(|s| SongDetails {
            id: s.id,
            slides: models::slides(&s.slides()),
            title: s.title,
            author: s.author,
            text: s.text,
            categories: models::ids(&categories),
            own_theme: s.theme,
            look: s.look,
            theme,
        }))
    }

    pub fn song_count(&self) -> Result<u32, String> {
        self.engine.library().song_count().map_err(message)
    }

    /// Salva un canto nuovo, o le modifiche a quello con questo `id`.
    /// Restituisce il suo id.
    pub fn save_song(
        &self,
        id: Option<i64>,
        title: String,
        author: String,
        text: String,
    ) -> Result<i64, String> {
        let draft = SongDraft { title, author, text };
        let mut library = self.engine.library();
        match id {
            Some(id) => library.update_song(id, &draft).map(|()| id),
            None => library.add_song(&draft),
        }
        .map_err(message)
    }

    pub fn duplicate_song(&self, id: i64) -> Result<i64, String> {
        self.engine.library().duplicate_song(id).map_err(message)
    }

    /// Se è in proiezione resta a schermo.
    pub fn delete_song(&self, id: i64) -> Result<(), String> {
        self.engine.delete_song(id).map_err(message)
    }

    /// Se è in proiezione resta a schermo.
    pub fn delete_bible(&self, id: i64) -> Result<(), String> {
        self.engine.delete_bible(id).map_err(message)
    }

    /// Una nuova importazione, con un collegamento suo alla libreria: ricerca
    /// e proiezione non si fermano.
    pub fn new_import(&self) -> Result<ImportJob, String> {
        self.reopen().map(ImportJob::new)
    }

    /// Salva canti, Bibbie e impostazioni in un file.
    pub fn export_library(&self, path: String) -> Result<(), String> {
        self.reopen()?.export_to(Path::new(&path)).map_err(message)
    }

    /// Sostituisce la libreria con una copia. La proiezione non si interrompe.
    pub fn restore_library(&self, path: String) -> Result<(), String> {
        self.engine.restore_from(Path::new(&path)).map_err(message)
    }

    pub fn bibles(&self) -> Result<Vec<BibleItem>, String> {
        let bibles = self.engine.library().bibles().map_err(message)?;
        Ok(bibles.into_iter().map(models::bible).collect())
    }

    pub fn active_bible(&self) -> Result<Option<BibleItem>, String> {
        let bible = self.engine.library().active_bible().map_err(message)?;
        Ok(bible.map(models::bible))
    }

    pub fn set_active_bible(&self, id: i64) -> Result<(), String> {
        self.engine.library().set_active_bible(id).map_err(message)
    }

    pub fn books(&self, bible_id: i64) -> Result<Vec<BookItem>, String> {
        let books = self.engine.library().books(bible_id).map_err(message)?;
        Ok(books
            .into_iter()
            .map(|b| BookItem {
                id: b.id,
                code: b.code,
                name: b.name,
                abbreviation: b.abbreviation,
                group: b.group.map(models::group),
                chapters: b.chapters.into_iter().map(|c| c as i32).collect(),
            })
            .collect())
    }

    /// Gli id dei libri che corrispondono alla ricerca.
    pub fn matching_books(&self, bible_id: i64, query: String) -> Result<Vec<i64>, String> {
        let books = self.engine.library().search_books(bible_id, &query).map_err(message)?;
        Ok(books.into_iter().map(|b| b.id).collect())
    }

    /// `None` se il capitolo non c'è.
    pub fn chapter(&self, book_id: i64, number: u32) -> Result<Option<ChapterDetails>, String> {
        let chapter = optional(self.engine.library().chapter(book_id, number))?;
        Ok(chapter.map(|c| ChapterDetails {
            book_id,
            number,
            title: c.title(),
            slides: models::slides(&c.slides()),
        }))
    }

    pub fn settings(&self) -> Result<HashMap<String, String>, String> {
        self.engine.library().settings().map_err(message)
    }

    pub fn set_setting(&self, key: String, value: String) -> Result<(), String> {
        self.engine.set_setting(&key, &value).map_err(message)
    }

    pub fn show_song(&self, song_id: i64, index: u32) -> Result<CommandOutcome, String> {
        self.run(Action::Show { item: Item::Song { song_id }, index: index as usize }, None)
    }

    pub fn show_chapter(
        &self,
        book_id: i64,
        chapter: u32,
        index: u32,
    ) -> Result<CommandOutcome, String> {
        let item = Item::Chapter { book_id, chapter };
        self.run(Action::Show { item, index: index as usize }, None)
    }

    /// `rev` è lo stato che si vedeva quando si è premuto.
    pub fn next(&self, rev: i64) -> Result<CommandOutcome, String> {
        self.run(Action::Next, Some(rev as u64))
    }

    pub fn previous(&self, rev: i64) -> Result<CommandOutcome, String> {
        self.run(Action::Previous, Some(rev as u64))
    }

    pub fn set_black(&self, black: bool) -> Result<CommandOutcome, String> {
        self.run(Action::Black(black), None)
    }

    pub fn clear(&self) -> Result<CommandOutcome, String> {
        self.run(Action::Clear, None)
    }

    fn reopen(&self) -> Result<Library, String> {
        let library = self.engine.library().reopen();
        library.expect("la libreria dell'app è sempre su file").map_err(message)
    }

    fn run(&self, action: Action, rev: Option<u64>) -> Result<CommandOutcome, String> {
        Ok(match self.engine.dispatch(action, rev) {
            Ok(_) => CommandOutcome::Done,
            Err(CommandError::Stale) => CommandOutcome::Stale,
            Err(CommandError::NothingLive) => CommandOutcome::NothingLive,
            Err(CommandError::AtStart) => CommandOutcome::AtStart,
            Err(CommandError::AtEnd) => CommandOutcome::AtEnd,
            Err(CommandError::NoSuchSlide | CommandError::Library(Error::NotFound)) => {
                CommandOutcome::Missing
            }
            Err(CommandError::Library(error)) => return Err(message(error)),
        })
    }
}

/// Il titolo nella barra della finestra.
#[frb(sync)]
pub fn set_window_title(title: String) {
    presenter_projector::set_window_title(&title);
}

/// Le slide che si ricavano da un testo, per l'anteprima mentre si scrive.
#[frb(sync)]
pub fn split_text(text: String) -> Vec<SlideData> {
    models::slides(&presenter_core::split_slides(&text))
}

/// I quadretti di un QR, una riga dopo l'altra: `true` dove è scuro. `None` se il
/// testo è troppo lungo.
#[frb(sync)]
pub fn qr_code(text: String) -> Option<Vec<bool>> {
    presenter_server::Qr::new(&text).map(|qr| qr.dark)
}

/// Ciò che non esiste più non è un errore.
fn optional<T>(result: presenter_core::Result<T>) -> Result<Option<T>, String> {
    match result {
        Ok(value) => Ok(Some(value)),
        Err(Error::NotFound) => Ok(None),
        Err(error) => Err(message(error)),
    }
}

pub(super) fn message(error: Error) -> String {
    capitalized(error)
}

fn capitalized(error: impl std::fmt::Display) -> String {
    let text = error.to_string();
    let mut letters = text.chars();
    letters.next().map_or_else(String::new, |c| c.to_uppercase().chain(letters).collect())
}
