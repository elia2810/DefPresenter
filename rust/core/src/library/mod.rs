//! La libreria: canti, Bibbie e impostazioni in un file SQLite.

mod backup;
mod bibles;
mod categories;
mod devices;
mod migrations;
mod setlist;
mod settings;
mod songs;
mod themes;

use std::ops::Deref;
use std::path::{Path, PathBuf};
use std::time::Duration;

use rusqlite::{Connection, OpenFlags, TransactionBehavior};

use crate::Result;

pub use bibles::{Bible, BibleBook, Chapter, NewBible, NewBook, NewVerse, Verse};
pub use categories::{Category, ListedSong};
pub use devices::Device;
pub use songs::{Song, SongDraft, SongSummary};

/// Un collegamento alla libreria.
///
/// Se ne possono aprire più di uno insieme: l'importazione usa il suo, così
/// la ricerca e la proiezione non si fermano mai.
pub struct Library {
    connection: Connection,
    path: Option<PathBuf>,
}

impl Library {
    /// La cartella della libreria, dove stanno anche le immagini e i video degli
    /// sfondi. `None` se è solo in memoria.
    pub fn folder(&self) -> Option<&Path> {
        self.path.as_deref().and_then(Path::parent)
    }

    /// Apre la libreria, creandola vuota se non c'è.
    ///
    /// Se il file viene da una versione precedente, prima di aggiornarlo ne
    /// salva una copia accanto.
    pub fn open(path: impl AsRef<Path>) -> Result<Self> {
        let path = path.as_ref();
        if let Some(folder) = path.parent() {
            std::fs::create_dir_all(folder)?;
        }
        let mut connection = Connection::open(path)?;
        connection.pragma_update(None, "journal_mode", "WAL")?;
        configure(&connection)?;
        migrations::run(&mut connection, Some(path), migrations::ALL)?;
        Ok(Self { connection, path: Some(path.to_owned()) })
    }

    /// Una libreria che vive solo in memoria, per prove e test.
    pub fn in_memory() -> Result<Self> {
        let mut connection = Connection::open_in_memory()?;
        configure(&connection)?;
        migrations::run(&mut connection, None, migrations::ALL)?;
        Ok(Self { connection, path: None })
    }

    /// Un secondo collegamento allo stesso file, per lavorare in sottofondo.
    /// `None` se la libreria vive solo in memoria.
    pub fn reopen(&self) -> Option<Result<Self>> {
        let path = self.path.clone()?;
        Some((|| {
            let flags = OpenFlags::SQLITE_OPEN_READ_WRITE | OpenFlags::SQLITE_OPEN_NO_MUTEX;
            let connection = Connection::open_with_flags(&path, flags)?;
            configure(&connection)?;
            Ok(Self { connection, path: Some(path) })
        })())
    }

    /// Cambia ogni volta che qualcosa viene scritto, da questo collegamento o
    /// da un altro. Serve a sapere quando rileggere, non cosa è cambiato.
    pub fn change_mark(&self) -> Result<(i64, u64)> {
        let others = self.connection.pragma_query_value(None, "data_version", |r| r.get(0))?;
        Ok((others, self.connection.total_changes()))
    }

    /// Raggruppa più modifiche: entrano tutte con [`Transaction::commit`],
    /// oppure nessuna.
    pub fn transaction(&mut self) -> Result<Transaction<'_>> {
        let inner = self.connection.transaction_with_behavior(TransactionBehavior::Immediate)?;
        Ok(Transaction { inner })
    }

    fn write<T>(&mut self, change: impl FnOnce(&Transaction<'_>) -> Result<T>) -> Result<T> {
        let transaction = self.transaction()?;
        let value = change(&transaction)?;
        transaction.commit()?;
        Ok(value)
    }
}

/// Modifiche in corso. Se non si chiama [`commit`](Self::commit), si annullano.
pub struct Transaction<'a> {
    inner: rusqlite::Transaction<'a>,
}

impl Transaction<'_> {
    pub fn commit(self) -> Result<()> {
        Ok(self.inner.commit()?)
    }
}

impl Deref for Transaction<'_> {
    type Target = Connection;

    fn deref(&self) -> &Connection {
        &self.inner
    }
}

fn configure(connection: &Connection) -> Result<()> {
    connection.busy_timeout(Duration::from_secs(10))?;
    connection.pragma_update(None, "foreign_keys", true)?;
    connection.pragma_update(None, "synchronous", "NORMAL")?;
    Ok(())
}
