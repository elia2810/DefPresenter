use std::path::PathBuf;

pub type Result<T, E = Error> = std::result::Result<T, E>;

#[derive(Debug, thiserror::Error)]
pub enum Error {
    #[error("errore del database: {0}")]
    Database(rusqlite::Error),
    #[error("il file della libreria è rovinato, oppure non è di DefPresenter")]
    Damaged,
    #[error("errore di lettura o scrittura: {0}")]
    Io(#[from] std::io::Error),
    #[error("la libreria è stata creata da una versione più recente di DefPresenter")]
    NewerLibrary,
    #[error("{0} non è una copia di sicurezza di DefPresenter")]
    NotALibrary(PathBuf),
    #[error("non trovato")]
    NotFound,
    #[error("manca il titolo")]
    EmptyTitle,
    #[error("manca il nome")]
    EmptyName,
    #[error("c'è già una categoria «{0}»")]
    CategoryExists(String),
}

impl From<rusqlite::Error> for Error {
    fn from(error: rusqlite::Error) -> Self {
        use rusqlite::ErrorCode::{DatabaseCorrupt, NotADatabase};
        match error.sqlite_error_code() {
            Some(DatabaseCorrupt | NotADatabase) => Self::Damaged,
            _ => Self::Database(error),
        }
    }
}
