//! Riepilogo prima di salvare, doppioni e salvataggio in un colpo solo.

use std::collections::HashMap;
use std::path::PathBuf;

use presenter_core::{Library, Result, SongDraft, fold};

use crate::{BibleFile, Document, ReadError, SongFile, read_file};

/// Cosa fare con un canto che ha lo stesso titolo ma un testo diverso.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Choice {
    KeepBoth,
    Replace,
    Skip,
}

#[derive(Debug)]
pub enum SongOutcome {
    New(SongFile),
    /// Identico a uno che c'è già: si salta.
    Same(SongFile),
    /// Stesso titolo, testo diverso: decide l'utente.
    Different(SongFile),
    Failed(ReadError),
}

#[derive(Debug)]
pub struct SongEntry {
    pub path: PathBuf,
    pub outcome: SongOutcome,
}

/// Canti letti e pronti da salvare. Finché non si chiama
/// [`apply`](Self::apply) la libreria non cambia.
#[derive(Debug, Default)]
pub struct SongImport {
    pub entries: Vec<SongEntry>,
}

#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct SongResult {
    pub added: usize,
    pub replaced: usize,
    pub skipped: usize,
    pub failed: usize,
}

/// Tutto ciò che c'era nei file scelti, riconosciuto dal contenuto.
#[derive(Debug, Default)]
pub struct Import {
    /// Contiene anche i file che non si riescono a leggere.
    pub songs: SongImport,
    pub bibles: Vec<BibleImport>,
}

impl Import {
    /// Legge tutti i file. Uno rovinato non ferma gli altri.
    ///
    /// `progress` riceve quanti file sono già letti: se risponde `false` ci si
    /// ferma e il risultato è `None`.
    pub fn read(
        files: &[PathBuf],
        library: &Library,
        progress: &mut dyn FnMut(usize) -> bool,
    ) -> Result<Option<Self>> {
        let mut seen: HashMap<String, Vec<SongDraft>> = HashMap::new();
        let mut import = Self::default();
        for (index, path) in files.iter().enumerate() {
            if !progress(index) {
                return Ok(None);
            }
            let outcome = match read_file(path) {
                Ok(Document::Song(song)) => compare(song, library, &mut seen)?,
                Ok(Document::Bible(file)) => {
                    import.bibles.push(BibleImport { path: path.clone(), file });
                    continue;
                }
                Err(error) => SongOutcome::Failed(error),
            };
            import.songs.entries.push(SongEntry { path: path.clone(), outcome });
        }
        Ok(progress(files.len()).then_some(import))
    }
}

impl SongImport {
    /// Salva tutto insieme. `choice` dice cosa fare con ogni doppione, dato il
    /// suo posto in [`entries`](Self::entries).
    ///
    /// I canti entrano nelle categorie con i nomi in `categories`, che si creano
    /// se mancano. Ci entrano anche quelli già in libreria e identici: chi
    /// importa in una categoria si aspetta di trovarceli tutti.
    ///
    /// Se `progress` risponde `false` la libreria resta com'era e il risultato
    /// è `None`.
    pub fn apply(
        &self,
        library: &mut Library,
        choice: &dyn Fn(usize) -> Choice,
        categories: &[String],
        progress: &mut dyn FnMut(usize) -> bool,
    ) -> Result<Option<SongResult>> {
        let library = library.transaction()?;
        let categories: Vec<i64> =
            categories.iter().map(|name| library.add_category(name)).collect::<Result<_>>()?;
        let mut result = SongResult::default();
        for (index, entry) in self.entries.iter().enumerate() {
            if !progress(index) {
                return Ok(None);
            }
            let id = match &entry.outcome {
                SongOutcome::New(song) => {
                    result.added += 1;
                    Some(library.add_song(&song.draft)?)
                }
                SongOutcome::Same(song) => {
                    result.skipped += 1;
                    let known = library.songs_titled(&song.draft.title)?;
                    known.iter().find(|s| s.text == song.draft.text).map(|s| s.id)
                }
                SongOutcome::Different(song) => match choice(index) {
                    Choice::Skip => {
                        result.skipped += 1;
                        None
                    }
                    Choice::KeepBoth => {
                        result.added += 1;
                        Some(library.add_song(&song.draft)?)
                    }
                    Choice::Replace => match library.songs_titled(&song.draft.title)?.first() {
                        Some(old) => {
                            library.update_song(old.id, &song.draft)?;
                            result.replaced += 1;
                            Some(old.id)
                        }
                        // L'altro era in questa importazione, ma è stato saltato.
                        None => {
                            result.added += 1;
                            Some(library.add_song(&song.draft)?)
                        }
                    },
                },
                SongOutcome::Failed(_) => {
                    result.failed += 1;
                    None
                }
            };
            for category in &categories {
                if let Some(id) = id {
                    library.put_in_category(id, *category)?;
                }
            }
        }
        if !progress(self.entries.len()) {
            return Ok(None);
        }
        library.commit()?;
        Ok(Some(result))
    }
}

/// Confronta un canto con la libreria e con i file già letti.
fn compare(
    song: SongFile,
    library: &Library,
    seen: &mut HashMap<String, Vec<SongDraft>>,
) -> Result<SongOutcome> {
    let key = fold(&song.draft.title);
    if !seen.contains_key(&key) {
        let saved = library.songs_titled(&song.draft.title)?;
        let drafts = saved
            .into_iter()
            .map(|s| SongDraft { title: s.title, author: s.author, text: s.text })
            .collect();
        seen.insert(key.clone(), drafts);
    }
    let others = seen.get_mut(&key).unwrap();
    // Un file senza autore non aggiunge nulla a un canto che ce l'ha.
    let same = |other: &SongDraft| {
        other.text == song.draft.text
            && (song.draft.author.is_empty() || fold(&other.author) == fold(&song.draft.author))
    };
    if others.iter().any(same) {
        return Ok(SongOutcome::Same(song));
    }
    let first = others.is_empty();
    others.push(song.draft.clone());
    Ok(if first { SongOutcome::New(song) } else { SongOutcome::Different(song) })
}

/// Una Bibbia letta e pronta da salvare. Nome e sigla si possono cambiare.
#[derive(Debug)]
pub struct BibleImport {
    pub path: PathBuf,
    pub file: BibleFile,
}

impl BibleImport {
    /// Salva la Bibbia e restituisce il suo id. Se `progress` risponde `false`
    /// non resta nulla e il risultato è `None`.
    pub fn apply(
        &self,
        library: &mut Library,
        progress: &mut dyn FnMut(usize) -> bool,
    ) -> Result<Option<i64>> {
        let library = library.transaction()?;
        let id = library.add_bible(&self.file.bible, progress)?;
        if id.is_some() {
            library.commit()?;
        }
        Ok(id)
    }
}
