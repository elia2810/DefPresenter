//! Cosa è in proiezione. Lo stato vive solo qui: PC, proiettore e telefoni
//! mandano comandi e ricevono lo stato aggiornato.

use std::path::Path;
use std::sync::mpsc::{Receiver, Sender, channel};
use std::sync::{Arc, Mutex, MutexGuard, PoisonError};

use crate::{Error, Library, Look, Slide};

/// Qualcosa che si può proiettare.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Item {
    Song { song_id: i64 },
    Chapter { book_id: i64, chapter: u32 },
}

/// Ciò che è in proiezione. Le slide sono una copia: se intanto il canto viene
/// modificato, a schermo resta la versione di prima.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Live {
    /// `None` se intanto è stato eliminato dalla libreria: resta a schermo, ma
    /// il suo id potrebbe passare a un altro canto.
    pub item: Option<Item>,
    /// "Canto di esempio" oppure "Giovanni 3".
    pub title: String,
    /// L'autore, o il nome della Bibbia.
    pub subtitle: String,
    pub slides: Arc<[Slide]>,
    pub index: usize,
    /// L'id del tema scelto per questo canto o per una sua categoria. `None` se
    /// vale quello dei canti o della Bibbia.
    pub theme: Option<String>,
    /// L'aspetto fatto apposta per questo canto. Come i temi, lo legge solo chi
    /// disegna.
    pub look: Option<String>,
}

impl Live {
    pub fn slide(&self) -> &Slide {
        &self.slides[self.index]
    }

    /// La slide "Dopo", se c'è.
    pub fn next(&self) -> Option<&Slide> {
        self.slides.get(self.index + 1)
    }
}

#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct State {
    /// Cresce a ogni cambio.
    pub rev: u64,
    pub black: bool,
    pub live: Option<Live>,
    pub look: Arc<Look>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Action {
    Show {
        item: Item,
        index: usize,
    },
    Next,
    Previous,
    GoTo(usize),
    /// Dice lo stato voluto invece di invertirlo: se due persone premono
    /// "Nero" insieme, lo schermo resta nero.
    Black(bool),
    /// Toglie tutto dalla proiezione.
    Clear,
}

#[derive(Debug, thiserror::Error)]
pub enum CommandError {
    #[error("lo stato è cambiato nel frattempo")]
    Stale,
    #[error("non c'è niente in proiezione")]
    NothingLive,
    #[error("sei già all'inizio")]
    AtStart,
    #[error("non c'è altro")]
    AtEnd,
    #[error("questa slide non esiste")]
    NoSuchSlide,
    #[error(transparent)]
    Library(#[from] Error),
}

/// Tiene insieme la libreria e lo stato della proiezione. Si può usare da più
/// thread.
pub struct Engine {
    library: Mutex<Library>,
    state: Mutex<Arc<State>>,
    listeners: Mutex<Vec<Sender<Arc<State>>>>,
}

impl Engine {
    pub fn new(library: Library) -> Self {
        let state = State { look: look(&library), ..State::default() };
        Self {
            library: Mutex::new(library),
            state: Mutex::new(Arc::new(state)),
            listeners: Mutex::default(),
        }
    }

    pub fn library(&self) -> MutexGuard<'_, Library> {
        lock(&self.library)
    }

    pub fn state(&self) -> Arc<State> {
        lock(&self.state).clone()
    }

    /// Riceve subito lo stato attuale, poi ogni cambio, nell'ordine giusto.
    pub fn subscribe(&self) -> Receiver<Arc<State>> {
        let (sender, receiver) = channel();
        // Con lo stato bloccato nessun cambio può infilarsi in mezzo.
        let state = lock(&self.state);
        let _ = sender.send(state.clone());
        lock(&self.listeners).push(sender);
        receiver
    }

    /// Esegue un comando e restituisce il nuovo stato.
    ///
    /// `rev` è lo stato che vedeva chi ha premuto. Avanti e indietro con un
    /// `rev` vecchio vengono rifiutati: se due persone premono "Avanti"
    /// insieme, si avanza di una slide sola.
    pub fn dispatch(&self, action: Action, rev: Option<u64>) -> Result<Arc<State>, CommandError> {
        // Il database si legge prima di bloccare lo stato: una lettura lenta
        // non deve fermare gli altri comandi.
        let shown = match action {
            Action::Show { item, index } => Some(self.load(item, index)?),
            _ => None,
        };

        let mut state = lock(&self.state);
        let moves = matches!(action, Action::Next | Action::Previous);
        if moves && rev.is_some_and(|r| r != state.rev) {
            return Err(CommandError::Stale);
        }

        let mut next = State::clone(&state);
        match action {
            Action::Show { .. } => {
                next.live = shown;
                next.black = false;
            }
            Action::Next => {
                let live = next.live.as_mut().ok_or(CommandError::NothingLive)?;
                if live.index + 1 >= live.slides.len() {
                    return Err(CommandError::AtEnd);
                }
                live.index += 1;
                next.black = false;
            }
            Action::Previous => {
                let live = next.live.as_mut().ok_or(CommandError::NothingLive)?;
                live.index = live.index.checked_sub(1).ok_or(CommandError::AtStart)?;
                next.black = false;
            }
            Action::GoTo(index) => {
                let live = next.live.as_mut().ok_or(CommandError::NothingLive)?;
                if index >= live.slides.len() {
                    return Err(CommandError::NoSuchSlide);
                }
                live.index = index;
                next.black = false;
            }
            Action::Black(black) => next.black = black,
            Action::Clear => {
                next.live = None;
                next.black = false;
            }
        }
        self.publish(&mut state, next);
        Ok(state.clone())
    }

    /// Salva un'impostazione. Se riguarda ciò che si vede sul proiettore cambia
    /// subito anche lì.
    pub fn set_setting(&self, key: &str, value: &str) -> crate::Result<()> {
        let mut library = self.library();
        library.set_setting(key, value)?;
        if Look::has(key) {
            self.change_look(&library);
        }
        Ok(())
    }

    fn change_look(&self, library: &Library) {
        let look = look(library);
        let mut state = lock(&self.state);
        let mut next = State { look, ..State::clone(&state) };
        if let Some(live) = &mut next.live
            && let Some(Item::Song { song_id }) = live.item
            && let Ok(theme) = library.theme_of(song_id)
            && let Ok(song) = library.song(song_id)
        {
            live.theme = theme;
            live.look = song.look;
        }
        self.publish(&mut state, next);
    }

    /// Cambia la libreria in un modo che può dare un altro tema a ciò che è in
    /// proiezione: lo schermo si aggiorna subito.
    fn restyle(&self, change: impl FnOnce(&mut Library) -> crate::Result<()>) -> crate::Result<()> {
        let mut library = self.library();
        change(&mut library)?;
        self.change_look(&library);
        Ok(())
    }

    /// Dà un tema a questi canti. Con `None` tornano a quello della categoria.
    pub fn set_song_theme(&self, songs: &[i64], theme: Option<&str>) -> crate::Result<()> {
        self.restyle(|library| library.set_song_theme(songs, theme))
    }

    /// Dà a un canto un aspetto fatto apposta. Con `None` torna a quello del tema.
    pub fn set_song_look(&self, song: i64, look: Option<&str>) -> crate::Result<()> {
        self.restyle(|library| library.set_song_look(song, look))
    }

    pub fn set_category_theme(&self, category: i64, theme: Option<&str>) -> crate::Result<()> {
        self.restyle(|library| library.set_category_theme(category, theme))
    }

    /// Il tema non c'è più: chi lo usava torna a quello solito.
    pub fn forget_theme(&self, theme: &str) -> crate::Result<()> {
        self.restyle(|library| library.forget_theme(theme))
    }

    /// Mette i canti in una categoria, o li toglie.
    pub fn categorize(&self, category: i64, songs: &[i64], inside: bool) -> crate::Result<()> {
        self.restyle(|library| library.categorize(category, songs, inside))
    }

    /// Elimina una categoria. I suoi canti restano.
    pub fn delete_category(&self, id: i64) -> crate::Result<()> {
        self.restyle(|library| library.delete_category(id))
    }

    /// Elimina un canto. Se è in proiezione resta a schermo.
    pub fn delete_song(&self, id: i64) -> crate::Result<()> {
        let mut library = self.library();
        library.delete_song(id)?;
        self.detach(|item| item == Item::Song { song_id: id });
        Ok(())
    }

    /// Elimina una Bibbia. Il capitolo in proiezione resta a schermo.
    pub fn delete_bible(&self, id: i64) -> crate::Result<()> {
        let mut library = self.library();
        let books = library.books(id)?;
        library.delete_bible(id)?;
        self.detach(|item| match item {
            Item::Chapter { book_id, .. } => books.iter().any(|b| b.id == book_id),
            Item::Song { .. } => false,
        });
        Ok(())
    }

    /// Sostituisce la libreria con una copia di sicurezza. Ciò che è in
    /// proiezione resta a schermo.
    pub fn restore_from(&self, source: &Path) -> crate::Result<()> {
        let mut library = self.library();
        library.restore_from(source)?;
        self.detach(|_| true);
        self.change_look(&library);
        Ok(())
    }

    /// Scollega dalla libreria ciò che è in proiezione, se non c'è più.
    fn detach(&self, gone: impl Fn(Item) -> bool) {
        let mut state = lock(&self.state);
        let mut next = State::clone(&state);
        if let Some(live) = &mut next.live
            && live.item.is_some_and(gone)
        {
            live.item = None;
            self.publish(&mut state, next);
        }
    }

    /// Fa diventare `next` lo stato attuale e avvisa chi ascolta.
    fn publish(&self, state: &mut Arc<State>, mut next: State) {
        if next == **state {
            return;
        }
        next.rev += 1;
        *state = Arc::new(next);
        // Chi non ascolta più viene tolto dall'elenco.
        lock(&self.listeners).retain(|l| l.send(state.clone()).is_ok());
    }

    fn load(&self, item: Item, index: usize) -> Result<Live, CommandError> {
        let library = self.library();
        let (title, subtitle, slides, theme, look) = match item {
            Item::Song { song_id } => {
                let song = library.song(song_id)?;
                let slides = song.slides();
                (song.title, song.author, slides, library.theme_of(song_id)?, song.look)
            }
            Item::Chapter { book_id, chapter } => {
                let chapter = library.chapter(book_id, chapter)?;
                let slides = chapter.slides();
                (chapter.title(), chapter.bible, slides, None, None)
            }
        };
        if index >= slides.len() {
            return Err(CommandError::NoSuchSlide);
        }
        Ok(Live { item: Some(item), title, subtitle, slides: slides.into(), index, theme, look })
    }
}

/// Se le impostazioni non si leggono si proietta con l'aspetto solito: meglio
/// che non proiettare.
fn look(library: &Library) -> Arc<Look> {
    let settings = library.settings().unwrap_or_default();
    Arc::new(Look::new(&settings, library.used_themes().unwrap_or_default()))
}

/// Un thread andato in errore non deve bloccare la proiezione: lo stato viene
/// sempre sostituito per intero, quindi resta valido.
fn lock<T>(mutex: &Mutex<T>) -> MutexGuard<'_, T> {
    mutex.lock().unwrap_or_else(PoisonError::into_inner)
}
