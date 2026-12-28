//! Database, ricerca, slide e stato della proiezione.
//!
//! Non dipende da rete, Flutter o interfaccia.
//!
//! - [`Library`]: canti, Bibbie e impostazioni, in un file SQLite.
//! - [`split_slides`]: l'unico punto in cui un testo diventa slide.
//! - [`Engine`]: cosa è in proiezione, e i comandi per cambiarlo.

mod books;
mod engine;
mod error;
mod library;
mod look;
mod slides;
mod text;

pub use books::{Book, BookGroup, CANON};
pub use engine::{Action, CommandError, Engine, Item, Live, State};
pub use error::{Error, Result};
pub use library::{
    Bible, BibleBook, Category, Chapter, Device, Library, ListedSong, NewBible, NewBook, NewVerse,
    Song, SongDraft, SongSummary, Transaction, Verse,
};
pub use look::Look;
pub use slides::{Slide, split_slides};
pub use text::{fold, normalize};
