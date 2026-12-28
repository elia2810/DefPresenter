//! Le categorie dei canti. Un canto può stare in più categorie, o in nessuna.

use std::collections::{HashMap, HashSet};

use rusqlite::{Connection, OptionalExtension, params};

use super::{Library, SongSummary, Transaction};
use crate::{Error, Result, fold, normalize};

/// Quanti colori diversi si danno alle categorie prima di ricominciare.
const COLORS: u32 = 8;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Category {
    pub id: i64,
    pub name: String,
    /// Un numero, non una tinta: quella la sceglie l'interfaccia.
    pub color: u32,
    pub song_count: u32,
    /// L'id del suo tema, se ne ha uno.
    pub theme: Option<String>,
}

/// Una riga dell'elenco dei canti, con le sue categorie.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ListedSong {
    pub song: SongSummary,
    /// Nell'ordine dell'elenco delle categorie.
    pub categories: Vec<i64>,
}

impl Library {
    /// Le categorie, nell'ordine in cui sono state create.
    pub fn categories(&self) -> Result<Vec<Category>> {
        let mut statement = self.connection.prepare_cached(
            "SELECT id, name, color,
                    (SELECT count(*) FROM song_categories WHERE category_id = categories.id),
                    theme
             FROM categories ORDER BY id",
        )?;
        let categories = statement.query_map([], |r| {
            Ok(Category {
                id: r.get(0)?,
                name: r.get(1)?,
                color: r.get(2)?,
                song_count: r.get(3)?,
                theme: r.get(4)?,
            })
        })?;
        Ok(categories.collect::<rusqlite::Result<_>>()?)
    }

    /// La categoria con questo nome, creandola se non c'è.
    pub fn add_category(&mut self, name: &str) -> Result<i64> {
        self.write(|t| t.add_category(name))
    }

    pub fn rename_category(&mut self, id: i64, name: &str) -> Result<()> {
        self.write(|t| {
            let name = checked(name)?;
            if category_named(t, &name)?.is_some_and(|other| other != id) {
                return Err(Error::CategoryExists(name));
            }
            let sql = "UPDATE categories SET name = ?2, name_key = ?3 WHERE id = ?1";
            match t.execute(sql, params![id, name, fold(&name)])? {
                0 => Err(Error::NotFound),
                _ => Ok(()),
            }
        })
    }

    /// Elimina la categoria. I suoi canti restano in libreria.
    pub fn delete_category(&mut self, id: i64) -> Result<()> {
        self.write(|t| match t.execute("DELETE FROM categories WHERE id = ?1", [id])? {
            0 => Err(Error::NotFound),
            _ => Ok(()),
        })
    }

    /// Mette i canti in una categoria, o li toglie. Un canto che intanto è
    /// stato eliminato si salta.
    pub fn categorize(&mut self, category: i64, songs: &[i64], inside: bool) -> Result<()> {
        self.write(|t| {
            for &song in songs {
                if inside {
                    t.put_in_category(song, category)?;
                } else {
                    t.execute(
                        "DELETE FROM song_categories WHERE song_id = ?1 AND category_id = ?2",
                        [song, category],
                    )?;
                }
            }
            Ok(())
        })
    }

    /// Le categorie di un canto.
    pub fn categories_of(&self, song: i64) -> Result<Vec<i64>> {
        let mut statement = self.connection.prepare_cached(
            "SELECT category_id FROM song_categories WHERE song_id = ?1 ORDER BY category_id",
        )?;
        let categories = statement.query_map([song], |r| r.get(0))?;
        Ok(categories.collect::<rusqlite::Result<_>>()?)
    }

    /// Come [`search_songs`](Self::search_songs), in tutta la libreria o in una
    /// categoria sola, con le categorie di ogni canto.
    pub fn list_songs(&self, query: &str, category: Option<i64>) -> Result<Vec<ListedSong>> {
        let mut categories: HashMap<i64, Vec<i64>> = HashMap::new();
        let mut statement = self.connection.prepare_cached(
            "SELECT song_id, category_id FROM song_categories ORDER BY song_id, category_id",
        )?;
        for row in statement.query_map([], |r| Ok((r.get(0)?, r.get(1)?)))? {
            let (song, category) = row?;
            categories.entry(song).or_default().push(category);
        }
        let found = self.search_songs(query)?.into_iter().map(|song| ListedSong {
            categories: categories.remove(&song.id).unwrap_or_default(),
            song,
        });
        Ok(match category {
            Some(id) => found.filter(|s| s.categories.contains(&id)).collect(),
            None => found.collect(),
        })
    }
}

impl Transaction<'_> {
    /// La categoria con questo nome, creandola se non c'è.
    pub fn add_category(&self, name: &str) -> Result<i64> {
        let name = checked(name)?;
        if let Some(id) = category_named(self, &name)? {
            return Ok(id);
        }
        self.execute(
            "INSERT INTO categories (name, name_key, color) VALUES (?1, ?2, ?3)",
            params![name, fold(&name), free_color(self)?],
        )?;
        Ok(self.last_insert_rowid())
    }

    /// Non fa nulla se il canto c'è già, o se canto o categoria non esistono più.
    pub fn put_in_category(&self, song: i64, category: i64) -> Result<()> {
        self.prepare_cached(
            "INSERT OR IGNORE INTO song_categories (song_id, category_id)
             SELECT songs.id, categories.id FROM songs, categories
             WHERE songs.id = ?1 AND categories.id = ?2",
        )?
        .execute([song, category])?;
        Ok(())
    }
}

fn category_named(connection: &Connection, name: &str) -> Result<Option<i64>> {
    let sql = "SELECT id FROM categories WHERE name_key = ?1";
    Ok(connection.query_row(sql, [fold(name)], |r| r.get(0)).optional()?)
}

/// Il primo colore che nessuno usa. Se sono finiti si ricomincia.
fn free_color(connection: &Connection) -> Result<u32> {
    let mut statement = connection.prepare("SELECT color FROM categories")?;
    let used: Vec<u32> = statement.query_map([], |r| r.get(0))?.collect::<rusqlite::Result<_>>()?;
    let count = used.len() as u32;
    let used: HashSet<u32> = used.into_iter().collect();
    Ok((0..COLORS).find(|c| !used.contains(c)).unwrap_or(count % COLORS))
}

fn checked(name: &str) -> Result<String> {
    let name = normalize(name).split_whitespace().collect::<Vec<_>>().join(" ");
    if name.is_empty() { Err(Error::EmptyName) } else { Ok(name) }
}
