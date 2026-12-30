//! Migrazioni numerate, con una copia di sicurezza prima di cominciare.

use std::path::{Path, PathBuf};

use rusqlite::Connection;

use crate::{Error, Result};

/// Distingue i file di DefPresenter dagli altri database: "DfPr".
pub(super) const APPLICATION_ID: i32 = 0x4466_5072;

/// In ordine. Una migrazione già uscita non si modifica: se ne aggiunge una.
pub(super) const ALL: &[&str] = &[
    include_str!("../../migrations/001_library.sql"),
    include_str!("../../migrations/002_categories.sql"),
    include_str!("../../migrations/003_themes.sql"),
    include_str!("../../migrations/004_song_look.sql"),
];

pub(super) fn version(connection: &Connection) -> Result<usize> {
    let version: u32 = connection.pragma_query_value(None, "user_version", |r| r.get(0))?;
    Ok(version as usize)
}

pub(super) fn run(
    connection: &mut Connection,
    path: Option<&Path>,
    migrations: &[&str],
) -> Result<()> {
    let current = version(connection)?;
    if current > migrations.len() {
        return Err(Error::NewerLibrary);
    }
    for (index, sql) in migrations.iter().enumerate().skip(current) {
        // Una copia sola, di com'era il file prima di cominciare. Una libreria
        // nuova non ha ancora nulla da salvare.
        if index == current
            && current > 0
            && let Some(path) = path
        {
            let copy = copy_path(path, index);
            // Una copia rimasta da un tentativo interrotto non è affidabile.
            match std::fs::remove_file(&copy) {
                Err(e) if e.kind() != std::io::ErrorKind::NotFound => return Err(e.into()),
                _ => {}
            }
            connection.execute("VACUUM INTO ?1", [copy.to_string_lossy()])?;
        }
        let transaction = connection.transaction()?;
        transaction.execute_batch(sql)?;
        transaction.pragma_update(None, "user_version", (index + 1) as u32)?;
        transaction.pragma_update(None, "application_id", APPLICATION_ID)?;
        transaction.commit()?;
    }
    Ok(())
}

/// Per esempio `libreria.db` alla versione 1 diventa `libreria.db.v1.bak`.
fn copy_path(path: &Path, version: usize) -> PathBuf {
    let mut name = path.file_name().unwrap_or_default().to_owned();
    name.push(format!(".v{version}.bak"));
    path.with_file_name(name)
}

#[cfg(test)]
mod tests {
    use super::*;

    const ONE: &str = "CREATE TABLE a (x TEXT);";
    const TWO: &str = "ALTER TABLE a ADD COLUMN y TEXT;";
    const THREE: &str = "ALTER TABLE a ADD COLUMN z TEXT;";

    fn count(connection: &Connection) -> i64 {
        connection.query_row("SELECT count(*) FROM a", [], |r| r.get(0)).unwrap()
    }

    #[test]
    fn copies_the_library_before_migrating() {
        let folder = tempfile::tempdir().unwrap();
        let path = folder.path().join("libreria.db");
        let mut connection = Connection::open(&path).unwrap();
        run(&mut connection, Some(&path), &[ONE]).unwrap();
        connection.execute("INSERT INTO a VALUES ('uno')", []).unwrap();
        assert_eq!(std::fs::read_dir(folder.path()).unwrap().count(), 1);

        run(&mut connection, Some(&path), &[ONE, TWO]).unwrap();

        assert_eq!(version(&connection).unwrap(), 2);
        let copy = Connection::open(folder.path().join("libreria.db.v1.bak")).unwrap();
        assert_eq!(version(&copy).unwrap(), 1);
        assert_eq!(count(&copy), 1);
    }

    #[test]
    fn a_new_library_leaves_no_copies() {
        let folder = tempfile::tempdir().unwrap();
        let path = folder.path().join("libreria.db");
        run(&mut Connection::open(&path).unwrap(), Some(&path), &[ONE, TWO, THREE]).unwrap();
        assert_eq!(std::fs::read_dir(folder.path()).unwrap().count(), 1);
    }

    #[test]
    fn many_steps_leave_one_copy() {
        let folder = tempfile::tempdir().unwrap();
        let path = folder.path().join("libreria.db");
        let mut connection = Connection::open(&path).unwrap();
        run(&mut connection, Some(&path), &[ONE]).unwrap();
        run(&mut connection, Some(&path), &[ONE, TWO, THREE]).unwrap();
        assert_eq!(version(&connection).unwrap(), 3);
        let files: Vec<_> = std::fs::read_dir(folder.path())
            .unwrap()
            .map(|f| f.unwrap().file_name().into_string().unwrap())
            .filter(|name| name.ends_with(".bak"))
            .collect();
        assert_eq!(files, ["libreria.db.v1.bak"]);
    }

    #[test]
    fn a_failed_migration_changes_nothing() {
        let mut connection = Connection::open_in_memory().unwrap();
        run(&mut connection, None, &[ONE]).unwrap();
        let broken = "CREATE TABLE b (x TEXT); SELECT * FROM non_esiste;";

        assert!(run(&mut connection, None, &[ONE, broken]).is_err());

        assert_eq!(version(&connection).unwrap(), 1);
        assert!(connection.prepare("SELECT * FROM b").is_err());
    }

    #[test]
    fn a_library_of_the_first_version_keeps_its_songs() {
        let mut connection = Connection::open_in_memory().unwrap();
        run(&mut connection, None, &ALL[..1]).unwrap();
        let song = "INSERT INTO songs (title, title_key, text, created_at, updated_at)
                    VALUES ('Uno', 'uno', 'x', 0, 0)";
        connection.execute(song, []).unwrap();

        run(&mut connection, None, ALL).unwrap();

        let count = |table: &str| -> i64 {
            let sql = format!("SELECT count(*) FROM {table}");
            connection.query_row(&sql, [], |r| r.get(0)).unwrap()
        };
        assert_eq!((count("songs"), count("categories"), count("setlist")), (1, 0, 0));
    }

    #[test]
    fn refuses_a_library_from_the_future() {
        let mut connection = Connection::open_in_memory().unwrap();
        run(&mut connection, None, &[ONE, TWO]).unwrap();
        assert!(matches!(run(&mut connection, None, &[ONE]), Err(Error::NewerLibrary)));
    }
}
