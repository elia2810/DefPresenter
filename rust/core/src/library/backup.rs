//! Tutta la libreria in un solo file, per copie di sicurezza e cambio di PC.

use std::path::{Path, PathBuf};

use rusqlite::{Connection, OpenFlags};

use super::{Library, configure, migrations};
use crate::{Error, Result};

impl Library {
    /// Salva canti, Bibbie e impostazioni in `target`, sostituendolo se c'è.
    ///
    /// I telefoni autorizzati e l'id del PC non ci sono: valgono solo qui.
    pub fn export_to(&self, target: &Path) -> Result<()> {
        // Si scrive accanto e si rinomina alla fine: una copia a metà non deve
        // mai prendere il posto di una buona.
        let temporary = TemporaryFile::beside(target);
        self.connection.execute("VACUUM INTO ?1", [temporary.0.to_string_lossy()])?;
        let copy = Connection::open(&temporary.0)?;
        copy.execute_batch(
            "DELETE FROM devices; DELETE FROM settings WHERE key = 'server_id'; VACUUM;",
        )?;
        copy.close().map_err(|(_, e)| e)?;
        std::fs::rename(&temporary.0, target)?;
        Ok(())
    }

    /// Sostituisce canti, Bibbie e impostazioni con quelli di una copia.
    ///
    /// Se qualcosa va storto la libreria resta com'era. I telefoni già
    /// autorizzati e l'id di questo PC non cambiano.
    pub fn restore_from(&mut self, source: &Path) -> Result<()> {
        let folder = self
            .path
            .as_deref()
            .and_then(Path::parent)
            .map_or_else(std::env::temp_dir, Path::to_owned);
        // Si lavora su una copia: il file dell'utente non si tocca, anche se
        // viene da una versione precedente e va aggiornato.
        let temporary = TemporaryFile::beside(&folder.join("ripristino"));
        check(source)?;
        std::fs::copy(source, &temporary.0)?;
        let mut copy = Connection::open(&temporary.0)?;
        configure(&copy)?;
        migrations::run(&mut copy, None, migrations::ALL)?;
        copy.close().map_err(|(_, e)| e)?;

        self.connection.execute("ATTACH ?1 AS source", [temporary.0.to_string_lossy()])?;
        let result = self.write(|t| {
            // Le Bibbie portano via i loro libri e versetti; i canti il loro indice,
            // la scaletta e il posto nelle categorie.
            t.execute_batch(
                "DELETE FROM songs; DELETE FROM categories; DELETE FROM bibles;
                 DELETE FROM settings WHERE key <> 'server_id';
                 INSERT INTO songs SELECT * FROM source.songs;
                 INSERT INTO categories SELECT * FROM source.categories;
                 INSERT INTO song_categories SELECT * FROM source.song_categories;
                 INSERT INTO setlist SELECT * FROM source.setlist;
                 INSERT INTO bibles SELECT * FROM source.bibles;
                 INSERT INTO bible_books SELECT * FROM source.bible_books;
                 INSERT INTO bible_verses SELECT * FROM source.bible_verses;
                 INSERT INTO settings SELECT * FROM source.settings
                 WHERE key <> 'server_id';",
            )?;
            Ok(())
        });
        self.connection.execute("DETACH source", [])?;
        result
    }
}

/// Vero solo per un file di DefPresenter integro e non più recente di noi.
fn check(source: &Path) -> Result<()> {
    std::fs::metadata(source)?;
    let not_a_library = || Error::NotALibrary(source.to_owned());
    let connection = Connection::open_with_flags(source, OpenFlags::SQLITE_OPEN_READ_ONLY)?;
    let id: i32 = connection
        .pragma_query_value(None, "application_id", |r| r.get(0))
        .map_err(|_| not_a_library())?;
    let state: String = connection
        .pragma_query_value(None, "quick_check", |r| r.get(0))
        .map_err(|_| not_a_library())?;
    if id != migrations::APPLICATION_ID || state != "ok" {
        return Err(not_a_library());
    }
    if migrations::version(&connection)? > migrations::ALL.len() {
        return Err(Error::NewerLibrary);
    }
    Ok(())
}

/// Un file provvisorio che sparisce anche in caso di errore.
struct TemporaryFile(PathBuf);

impl TemporaryFile {
    fn beside(path: &Path) -> Self {
        let mut name = path.file_name().unwrap_or_default().to_owned();
        name.push(format!(".{}.tmp", std::process::id()));
        let path = path.with_file_name(name);
        let _ = std::fs::remove_file(&path);
        Self(path)
    }
}

impl Drop for TemporaryFile {
    fn drop(&mut self) {
        let _ = std::fs::remove_file(&self.0);
    }
}
