//! Lettura di Bibbie e canti dai vari formati.
//!
//! Si procede sempre in due tempi: prima si legge tutto e si prepara un
//! riepilogo ([`SongImport`], [`BibleImport`]), poi si salva in un colpo solo.
//! Annullando o in caso di errore non resta nulla a metà.

mod bible;
mod document;
mod encoding;
mod files;
mod plan;
mod song;
mod xml;

pub use bible::{BibleFile, BibleProblem};
pub use document::{Document, Format, ReadError, read_bytes, read_file};
pub use files::collect;
pub use plan::{BibleImport, Choice, SongEntry, SongImport, SongOutcome, SongResult};
pub use song::SongFile;
