//! Cosa è in proiezione. Lo stato vive solo qui: PC, proiettore e telefoni
//! mandano comandi e ricevono lo stato aggiornato.

use std::sync::mpsc::{Receiver, Sender, channel};
use std::sync::{Arc, Mutex, MutexGuard, PoisonError};

use crate::{Error, Library, Slide};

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
    pub item: Item,
    /// "Canto di esempio" oppure "Giovanni 3".
    pub title: String,
    /// L'autore, o il nome della Bibbia.
    pub subtitle: String,
    pub slides: Arc<[Slide]>,
    pub index: usize,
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
        Self { library: Mutex::new(library), state: Mutex::default(), listeners: Mutex::default() }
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
        if next == **state {
            return Ok(state.clone());
        }
        next.rev += 1;
        *state = Arc::new(next);
        // Chi non ascolta più viene tolto dall'elenco.
        lock(&self.listeners).retain(|l| l.send(state.clone()).is_ok());
        Ok(state.clone())
    }

    fn load(&self, item: Item, index: usize) -> Result<Live, CommandError> {
        let library = self.library();
        let (title, subtitle, slides) = match item {
            Item::Song { song_id } => {
                let song = library.song(song_id)?;
                let slides = song.slides();
                (song.title, song.author, slides)
            }
            Item::Chapter { book_id, chapter } => {
                let chapter = library.chapter(book_id, chapter)?;
                let slides = chapter.slides();
                (chapter.title(), chapter.bible, slides)
            }
        };
        if index >= slides.len() {
            return Err(CommandError::NoSuchSlide);
        }
        Ok(Live { item, title, subtitle, slides: slides.into(), index })
    }
}

/// Un thread andato in errore non deve bloccare la proiezione: lo stato viene
/// sempre sostituito per intero, quindi resta valido.
fn lock<T>(mutex: &Mutex<T>) -> MutexGuard<'_, T> {
    mutex.lock().unwrap_or_else(PoisonError::into_inner)
}
