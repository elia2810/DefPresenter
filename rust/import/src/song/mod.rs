//! Lettori dei canti. Tutti producono un unico testo, con righe vuote tra le
//! slide ed etichette come `[Ritornello]`.

pub mod chordpro;
pub mod openlyrics;
pub mod opensong;
mod section;
pub mod txt;

use presenter_core::{SongDraft, split_slides};

use crate::{Format, ReadError};

/// Un canto letto da un file.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SongFile {
    pub format: Format,
    pub draft: SongDraft,
    /// Cose da sapere, da mostrare così come sono.
    pub notes: Vec<String>,
}

impl SongFile {
    /// Senza titolo nel file, vale il nome del file.
    fn new(
        format: Format,
        title: &str,
        author: &str,
        text: &str,
        stem: &str,
    ) -> Result<Self, ReadError> {
        let title = if title.trim().is_empty() { stem } else { title };
        let draft = SongDraft { title: title.into(), author: author.into(), text: text.into() }
            .normalized();
        if split_slides(&draft.text).is_empty() {
            return Err(ReadError::NoLyrics);
        }
        Ok(Self { format, draft, notes: Vec::new() })
    }
}

/// Una riga di testo cantato, con spazi singoli.
fn clean_line(line: &str) -> String {
    line.split_whitespace().collect::<Vec<_>>().join(" ")
}
