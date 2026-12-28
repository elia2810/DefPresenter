use std::path::PathBuf;
use std::sync::atomic::{AtomicBool, AtomicU32, Ordering};
use std::sync::{Mutex, PoisonError};

use flutter_rust_bridge::frb;
use presenter_core::{Library, split_slides};
use presenter_import::{self as import, Choice, Format, Import, SongOutcome, collect};

use super::presenter::message;

/// Un'importazione: si leggono i file, si mostra cosa c'è dentro e poi si
/// salva. Finché non si salva la libreria non cambia.
#[frb(opaque)]
pub struct ImportJob {
    library: Mutex<Library>,
    content: Mutex<Import>,
    cancelled: AtomicBool,
    done: AtomicU32,
    total: AtomicU32,
}

pub struct ImportProgress {
    pub done: u32,
    pub total: u32,
}

/// Cosa c'è nei file scelti.
pub struct ImportPreview {
    /// Contiene anche i file che non si riescono a leggere.
    pub songs: Vec<ImportSong>,
    pub bibles: Vec<ImportBible>,
}

pub struct ImportSong {
    /// Il nome del file, senza cartella.
    pub file: String,
    pub title: String,
    /// Vuoto per i TXT: è il caso normale.
    pub format: String,
    pub slides: u32,
    pub status: ImportStatus,
    /// Perché non entra, oppure cosa è cambiato nel leggerlo.
    pub notes: Vec<String>,
}

pub enum ImportStatus {
    New,
    /// Identico a uno che c'è già.
    Same,
    /// Stesso titolo, testo diverso: decide l'utente.
    Different,
    Failed,
}

pub struct ImportBible {
    pub file: String,
    pub format: String,
    pub name: String,
    pub abbreviation: String,
    pub books: u32,
    pub chapters: u32,
    pub verses: u32,
    pub problems: Vec<ImportProblem>,
}

pub struct ImportProblem {
    pub title: String,
    pub consequence: String,
}

pub enum DuplicateChoice {
    KeepBoth,
    Replace,
    Skip,
}

pub struct ImportResult {
    pub added: u32,
    pub replaced: u32,
    pub skipped: u32,
}

impl ImportJob {
    #[frb(ignore)]
    pub(super) fn new(library: Library) -> Self {
        Self {
            library: Mutex::new(library),
            content: Mutex::default(),
            cancelled: AtomicBool::new(false),
            done: AtomicU32::new(0),
            total: AtomicU32::new(0),
        }
    }

    /// Legge file e cartelle. `None` se si annulla.
    pub fn read(&self, paths: Vec<String>) -> Result<Option<ImportPreview>, String> {
        let paths: Vec<PathBuf> = paths.into_iter().map(PathBuf::from).collect();
        let files = collect(&paths).map_err(|e| message(e.into()))?;
        self.start(files.len());
        let library = self.library.lock().unwrap_or_else(PoisonError::into_inner);
        let found = Import::read(&files, &library, &mut |done| self.step(done)).map_err(message)?;
        let Some(found) = found else { return Ok(None) };
        let preview = ImportPreview {
            songs: found.songs.entries.iter().map(song).collect(),
            bibles: found.bibles.iter().map(bible).collect(),
        };
        *self.content.lock().unwrap_or_else(PoisonError::into_inner) = found;
        Ok(Some(preview))
    }

    /// Salva i canti letti. `choices` ha una scelta per ogni canto
    /// dell'anteprima; conta solo per i doppioni. `categories` sono i nomi di
    /// quelle in cui metterli: se mancano si creano. `None` se si annulla.
    pub fn save_songs(
        &self,
        choices: Vec<DuplicateChoice>,
        categories: Vec<String>,
    ) -> Result<Option<ImportResult>, String> {
        let mut library = self.library.lock().unwrap_or_else(PoisonError::into_inner);
        let content = self.content.lock().unwrap_or_else(PoisonError::into_inner);
        self.start(content.songs.entries.len());
        let choice = |index: usize| match choices.get(index) {
            Some(DuplicateChoice::KeepBoth) => Choice::KeepBoth,
            Some(DuplicateChoice::Replace) => Choice::Replace,
            Some(DuplicateChoice::Skip) | None => Choice::Skip,
        };
        let result = content
            .songs
            .apply(&mut library, &choice, &categories, &mut |done| self.step(done))
            .map_err(message)?;
        Ok(result.map(|r| ImportResult {
            added: r.added as u32,
            replaced: r.replaced as u32,
            skipped: r.skipped as u32,
        }))
    }

    /// Salva una Bibbia letta, dato il suo posto nell'anteprima. Restituisce
    /// il suo id, o `None` se si annulla.
    pub fn save_bible(
        &self,
        index: u32,
        name: String,
        abbreviation: String,
    ) -> Result<Option<i64>, String> {
        let mut library = self.library.lock().unwrap_or_else(PoisonError::into_inner);
        let mut content = self.content.lock().unwrap_or_else(PoisonError::into_inner);
        let bible = &mut content.bibles[index as usize];
        bible.file.bible.name = name;
        bible.file.bible.abbreviation = abbreviation;
        self.start(bible.file.bible.books.len());
        bible.apply(&mut library, &mut |done| self.step(done)).map_err(message)
    }

    /// A che punto è il lavoro in corso.
    #[frb(sync)]
    pub fn progress(&self) -> ImportProgress {
        ImportProgress {
            done: self.done.load(Ordering::Relaxed),
            total: self.total.load(Ordering::Relaxed),
        }
    }

    /// Ferma il lavoro in corso. Non resta nulla a metà.
    #[frb(sync)]
    pub fn cancel(&self) {
        self.cancelled.store(true, Ordering::Relaxed);
    }

    fn start(&self, total: usize) {
        self.done.store(0, Ordering::Relaxed);
        self.total.store(total as u32, Ordering::Relaxed);
    }

    fn step(&self, done: usize) -> bool {
        self.done.store(done as u32, Ordering::Relaxed);
        !self.cancelled.load(Ordering::Relaxed)
    }
}

fn song(entry: &import::SongEntry) -> ImportSong {
    let file = entry.path.file_name().unwrap_or_default().to_string_lossy().into_owned();
    let (status, song) = match &entry.outcome {
        SongOutcome::New(song) => (ImportStatus::New, song),
        SongOutcome::Same(song) => (ImportStatus::Same, song),
        SongOutcome::Different(song) => (ImportStatus::Different, song),
        SongOutcome::Failed(error) => {
            return ImportSong {
                title: file.clone(),
                file,
                format: String::new(),
                slides: 0,
                status: ImportStatus::Failed,
                notes: vec![error.to_string()],
            };
        }
    };
    ImportSong {
        file,
        title: song.draft.title.clone(),
        format: match song.format {
            Format::Text => String::new(),
            format => format.to_string(),
        },
        slides: split_slides(&song.draft.text).len() as u32,
        status,
        notes: song.notes.clone(),
    }
}

fn bible(import: &import::BibleImport) -> ImportBible {
    let file = &import.file;
    ImportBible {
        file: import.path.file_name().unwrap_or_default().to_string_lossy().into_owned(),
        format: file.format.to_string(),
        name: file.bible.name.clone(),
        abbreviation: file.bible.abbreviation.clone(),
        books: file.book_count() as u32,
        chapters: file.chapter_count() as u32,
        verses: file.verse_count() as u32,
        problems: file
            .problems
            .iter()
            .map(|p| ImportProblem {
                title: p.to_string(),
                consequence: p.consequence().to_owned(),
            })
            .collect(),
    }
}
