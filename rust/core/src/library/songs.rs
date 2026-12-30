use std::time::{SystemTime, UNIX_EPOCH};

use rusqlite::{Connection, OptionalExtension, Row, params};

use super::{Library, Transaction};
use crate::{Error, Result, Slide, fold, normalize, split_slides};

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Song {
    pub id: i64,
    pub title: String,
    pub author: String,
    pub text: String,
    /// Millisecondi dal 1970.
    pub created_at: i64,
    pub updated_at: i64,
    /// L'id del tema scelto per lui, se ne ha uno.
    pub theme: Option<String>,
    /// L'aspetto fatto apposta per lui, com'è scritto dall'interfaccia.
    pub look: Option<String>,
}

impl Song {
    pub fn slides(&self) -> Vec<Slide> {
        split_slides(&self.text)
    }
}

/// Una riga dell'elenco.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SongSummary {
    pub id: i64,
    pub title: String,
    pub author: String,
}

/// Un canto ancora da salvare, scritto a mano o letto da un file.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct SongDraft {
    pub title: String,
    pub author: String,
    pub text: String,
}

impl SongDraft {
    /// La forma che finisce nel database.
    pub fn normalized(&self) -> Self {
        let one_line = |s: &str| normalize(s).split_whitespace().collect::<Vec<_>>().join(" ");
        Self {
            title: one_line(&self.title),
            author: one_line(&self.author),
            text: normalize(&self.text),
        }
    }
}

impl Library {
    pub fn add_song(&mut self, draft: &SongDraft) -> Result<i64> {
        self.write(|t| t.add_song(draft))
    }

    pub fn update_song(&mut self, id: i64, draft: &SongDraft) -> Result<()> {
        self.write(|t| t.update_song(id, draft))
    }

    pub fn delete_song(&mut self, id: i64) -> Result<()> {
        self.write(|t| match t.execute("DELETE FROM songs WHERE id = ?1", [id])? {
            0 => Err(Error::NotFound),
            _ => Ok(()),
        })
    }

    /// Una copia del canto, con le stesse categorie, lo stesso aspetto e con un titolo che non
    /// c'è ancora.
    pub fn duplicate_song(&mut self, id: i64) -> Result<i64> {
        self.write(|t| {
            let original = song(t, id)?;
            let mut title = format!("{} (copia)", original.title);
            for number in 2.. {
                if t.songs_titled(&title)?.is_empty() {
                    break;
                }
                title = format!("{} (copia {number})", original.title);
            }
            let draft = SongDraft { title, author: original.author, text: original.text };
            let copy = t.add_song(&draft)?;
            t.execute(
                "INSERT INTO song_categories (song_id, category_id)
                 SELECT ?2, category_id FROM song_categories WHERE song_id = ?1",
                [id, copy],
            )?;
            t.execute(
                "UPDATE songs SET theme = ?2, look = ?3 WHERE id = ?1",
                params![copy, original.theme, original.look],
            )?;
            Ok(copy)
        })
    }

    pub fn song(&self, id: i64) -> Result<Song> {
        song(&self.connection, id)
    }

    /// Canti con lo stesso titolo, senza badare ad accenti e maiuscole.
    pub fn songs_titled(&self, title: &str) -> Result<Vec<Song>> {
        songs_titled(&self.connection, title)
    }

    pub fn song_count(&self) -> Result<u32> {
        Ok(self.connection.query_row("SELECT count(*) FROM songs", [], |r| r.get(0))?)
    }

    /// Canti che contengono tutte le parole cercate, nel titolo, nell'autore o
    /// nel testo. Le parole possono essere incomplete e senza accenti.
    ///
    /// Prima viene il titolo identico a ciò che si cerca, poi quelli che iniziano
    /// così, quelli che lo contengono e quelli con le stesse parole sparse. In
    /// fondo i canti che hanno le parole solo nell'autore o nel testo.
    ///
    /// Con una ricerca vuota restituisce tutti i canti in ordine alfabetico.
    pub fn search_songs(&self, query: &str) -> Result<Vec<SongSummary>> {
        let summary =
            |r: &Row| Ok(SongSummary { id: r.get(0)?, title: r.get(1)?, author: r.get(2)? });
        let rows = match fts_query(query) {
            None if query.trim().is_empty() => self
                .connection
                .prepare_cached("SELECT id, title, author FROM songs ORDER BY title_key, id")?
                .query_map([], summary)?
                .collect(),
            // Solo punteggiatura: niente da cercare.
            None => Ok(Vec::new()),
            // Il titolo pesa più dell'autore, e l'autore più del testo. Da solo
            // non basta: conta anche la lunghezza del testo, e un titolo
            // identico può finire dietro a uno che somiglia.
            Some(fts) => self
                .connection
                .prepare_cached(
                    "SELECT s.id, s.title, s.author, s.title_key
                     FROM songs_fts JOIN songs s ON s.id = songs_fts.rowid
                     WHERE songs_fts MATCH ?1
                     ORDER BY bm25(songs_fts, 20.0, 5.0, 1.0), s.title_key, s.id",
                )?
                .query_map([fts], |r| Ok((summary(r)?, r.get::<_, String>(3)?)))?
                .collect::<rusqlite::Result<Vec<_>>>()
                .map(|found| closest_title_first(query, found)),
        };
        Ok(rows?)
    }
}

impl Transaction<'_> {
    pub fn add_song(&self, draft: &SongDraft) -> Result<i64> {
        let draft = checked(draft)?;
        let now = now();
        self.execute(
            "INSERT INTO songs (title, title_key, author, text, created_at, updated_at)
             VALUES (?1, ?2, ?3, ?4, ?5, ?5)",
            params![draft.title, fold(&draft.title), draft.author, draft.text, now],
        )?;
        Ok(self.last_insert_rowid())
    }

    pub fn update_song(&self, id: i64, draft: &SongDraft) -> Result<()> {
        let draft = checked(draft)?;
        let changed = self.execute(
            "UPDATE songs SET title = ?2, title_key = ?3, author = ?4, text = ?5, updated_at = ?6
             WHERE id = ?1",
            params![id, draft.title, fold(&draft.title), draft.author, draft.text, now()],
        )?;
        if changed == 0 { Err(Error::NotFound) } else { Ok(()) }
    }

    pub fn songs_titled(&self, title: &str) -> Result<Vec<Song>> {
        songs_titled(self, title)
    }
}

fn songs_titled(connection: &Connection, title: &str) -> Result<Vec<Song>> {
    let mut statement = connection.prepare_cached(
        "SELECT id, title, author, text, created_at, updated_at, theme, look
         FROM songs WHERE title_key = ?1 ORDER BY id",
    )?;
    let songs = statement.query_map([fold(title)], read_song)?;
    Ok(songs.collect::<rusqlite::Result<_>>()?)
}

fn song(connection: &Connection, id: i64) -> Result<Song> {
    connection
        .prepare_cached(
            "SELECT id, title, author, text, created_at, updated_at, theme, look
             FROM songs WHERE id = ?1",
        )?
        .query_row([id], read_song)
        .optional()?
        .ok_or(Error::NotFound)
}

fn read_song(r: &Row) -> rusqlite::Result<Song> {
    Ok(Song {
        id: r.get(0)?,
        title: r.get(1)?,
        author: r.get(2)?,
        text: r.get(3)?,
        created_at: r.get(4)?,
        updated_at: r.get(5)?,
        theme: r.get(6)?,
        look: r.get(7)?,
    })
}

fn checked(draft: &SongDraft) -> Result<SongDraft> {
    let draft = draft.normalized();
    if draft.title.is_empty() { Err(Error::EmptyTitle) } else { Ok(draft) }
}

/// Trasforma ciò che scrive l'utente in una ricerca FTS5, senza che virgolette
/// o parole come AND abbiano un significato speciale.
///
/// `l'amo` diventa `"l amo"*`: le parti unite da un segno restano vicine.
fn fts_query(query: &str) -> Option<String> {
    let words: Vec<String> = query
        .split_whitespace()
        .filter_map(|word| {
            let parts: Vec<&str> =
                word.split(|c: char| !c.is_alphanumeric()).filter(|p| !p.is_empty()).collect();
            (!parts.is_empty()).then(|| format!("\"{}\"*", parts.join(" ")))
        })
        .collect();
    (!words.is_empty()).then(|| words.join(" "))
}

/// Riordina i canti trovati secondo quanto il titolo somiglia alla ricerca. A
/// parità resta l'ordine di prima.
fn closest_title_first(query: &str, found: Vec<(SongSummary, String)>) -> Vec<SongSummary> {
    let query = words(&fold(query)).join(" ");
    let mut ranked: Vec<_> =
        found.into_iter().map(|(song, key)| (title_rank(&query, &key), song)).collect();
    ranked.sort_by_key(|(rank, _)| *rank);
    ranked.into_iter().map(|(_, song)| song).collect()
}

/// Quanto un titolo è lontano dalla ricerca, e quante parole ha: tra due titoli
/// simili è più probabile il più corto.
///
/// Il numero davanti al titolo, come in "526. Titolo", non fa differenza, ma si
/// può cercare anche quello.
fn title_rank(query: &str, title_key: &str) -> (u8, usize) {
    let full = words(title_key);
    let numbered = full.len() > 1 && full[0].bytes().all(|b| b.is_ascii_digit());
    let title = if numbered { &full[1..] } else { &full[..] };
    let (plain, whole) = (title.join(" "), full.join(" "));
    let has_word = |start: &str| full.iter().any(|w| w.starts_with(start));

    let rank = if plain == query || whole == query || (numbered && full[0] == query) {
        0
    } else if plain.starts_with(query) || whole.starts_with(query) {
        1
    } else if format!(" {plain}").contains(&format!(" {query}")) {
        2
    } else if query.split(' ').all(has_word) {
        3
    } else {
        return (4, 0);
    };
    (rank, title.len())
}

/// Le parole di un testo, senza punteggiatura.
fn words(text: &str) -> Vec<&str> {
    text.split(|c: char| !c.is_alphanumeric()).filter(|w| !w.is_empty()).collect()
}

fn now() -> i64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map_or(0, |d| d.as_millis() as i64)
}
