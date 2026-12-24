use rusqlite::{OptionalExtension, Row, params};

use super::{Library, Transaction};
use crate::{BookGroup, Error, Result, Slide, fold, normalize};

const ACTIVE_BIBLE: &str = "active_bible";

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Bible {
    pub id: i64,
    pub name: String,
    pub abbreviation: String,
    pub language: String,
    pub source_file: String,
    pub book_count: u32,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct BibleBook {
    pub id: i64,
    pub bible_id: i64,
    /// Codice standard, vuoto se il libro non è stato riconosciuto.
    pub code: String,
    pub name: String,
    pub abbreviation: String,
    pub group: Option<BookGroup>,
    /// I capitoli presenti, in ordine. Di solito 1, 2, 3 e così via.
    pub chapters: Vec<u32>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Verse {
    pub number: u32,
    /// Diverso da `number` quando la traduzione unisce più versetti.
    pub last: u32,
    pub text: String,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Chapter {
    pub bible: String,
    pub book: String,
    pub number: u32,
    pub verses: Vec<Verse>,
}

impl Chapter {
    /// Per esempio "Giovanni 3".
    pub fn title(&self) -> String {
        format!("{} {}", self.book, self.number)
    }

    /// Un versetto per slide. Quelli senza testo non si possono proiettare,
    /// quindi non ci sono.
    pub fn slides(&self) -> Vec<Slide> {
        self.verses
            .iter()
            .filter(|v| !v.text.is_empty())
            .map(|v| {
                let (word, numbers) = if v.last > v.number {
                    ("Versetti", format!("{}-{}", v.number, v.last))
                } else {
                    ("Versetto", v.number.to_string())
                };
                Slide {
                    label: format!("{word} {numbers}"),
                    text: v.text.clone(),
                    reference: Some(format!("{}:{numbers}", self.title())),
                }
            })
            .collect()
    }
}

/// Una Bibbia letta da un file, ancora da salvare.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct NewBible {
    pub name: String,
    pub abbreviation: String,
    pub language: String,
    pub source_file: String,
    pub books: Vec<NewBook>,
}

#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct NewBook {
    pub code: String,
    pub name: String,
    pub abbreviation: String,
    pub group: Option<BookGroup>,
    pub verses: Vec<NewVerse>,
}

#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct NewVerse {
    pub chapter: u32,
    pub number: u32,
    pub last: u32,
    pub text: String,
}

impl Library {
    pub fn add_bible(&mut self, bible: &NewBible) -> Result<i64> {
        self.write(|t| t.add_bible(bible, &mut |_| true)).map(|id| id.expect("nessuno la annulla"))
    }

    pub fn delete_bible(&mut self, id: i64) -> Result<()> {
        self.write(|t| match t.execute("DELETE FROM bibles WHERE id = ?1", [id])? {
            0 => Err(Error::NotFound),
            _ => Ok(()),
        })
    }

    pub fn bibles(&self) -> Result<Vec<Bible>> {
        let mut statement = self.connection.prepare_cached(
            "SELECT id, name, abbreviation, language, source_file,
                    (SELECT count(*) FROM bible_books b WHERE b.bible_id = bibles.id)
             FROM bibles ORDER BY id",
        )?;
        let bibles = statement.query_map([], |r| {
            Ok(Bible {
                id: r.get(0)?,
                name: r.get(1)?,
                abbreviation: r.get(2)?,
                language: r.get(3)?,
                source_file: r.get(4)?,
                book_count: r.get(5)?,
            })
        })?;
        Ok(bibles.collect::<rusqlite::Result<_>>()?)
    }

    /// La Bibbia scelta dall'utente, o la prima se quella scelta non c'è più.
    pub fn active_bible(&self) -> Result<Option<Bible>> {
        let chosen: Option<i64> = self.setting(ACTIVE_BIBLE)?.and_then(|v| v.parse().ok());
        let mut bibles = self.bibles()?;
        let index = bibles.iter().position(|b| Some(b.id) == chosen).unwrap_or(0);
        Ok((!bibles.is_empty()).then(|| bibles.swap_remove(index)))
    }

    pub fn set_active_bible(&mut self, id: i64) -> Result<()> {
        if !self.bibles()?.iter().any(|b| b.id == id) {
            return Err(Error::NotFound);
        }
        self.set_setting(ACTIVE_BIBLE, &id.to_string())
    }

    /// I libri presenti, nell'ordine della Bibbia.
    pub fn books(&self, bible_id: i64) -> Result<Vec<BibleBook>> {
        let mut statement = self.connection.prepare_cached(
            "SELECT b.id, b.bible_id, b.code, b.name, b.abbreviation, b.book_group,
                    (SELECT group_concat(chapter) FROM
                        (SELECT DISTINCT chapter FROM bible_verses v
                         WHERE v.book_id = b.id ORDER BY chapter))
             FROM bible_books b WHERE b.bible_id = ?1 ORDER BY b.position",
        )?;
        let books = statement.query_map([bible_id], read_book)?;
        Ok(books.collect::<rusqlite::Result<_>>()?)
    }

    /// Libri il cui nome contiene ciò che si cerca, o la cui sigla comincia così.
    pub fn search_books(&self, bible_id: i64, query: &str) -> Result<Vec<BibleBook>> {
        let query = fold(query);
        let compact = query.replace(' ', "");
        let mut books = self.books(bible_id)?;
        books.retain(|b| {
            let name = fold(&b.name);
            name.contains(&query)
                || name.replace(' ', "").contains(&compact)
                || fold(&b.abbreviation).starts_with(&compact)
        });
        Ok(books)
    }

    pub fn chapter(&self, book_id: i64, number: u32) -> Result<Chapter> {
        let (bible, book) = self
            .connection
            .prepare_cached(
                "SELECT bibles.name, b.name FROM bible_books b
                 JOIN bibles ON bibles.id = b.bible_id WHERE b.id = ?1",
            )?
            .query_row([book_id], |r| Ok((r.get(0)?, r.get(1)?)))
            .optional()?
            .ok_or(Error::NotFound)?;
        let mut statement = self.connection.prepare_cached(
            "SELECT verse, last_verse, text FROM bible_verses
             WHERE book_id = ?1 AND chapter = ?2 ORDER BY verse",
        )?;
        let verses = statement
            .query_map(params![book_id, number], |r| {
                Ok(Verse { number: r.get(0)?, last: r.get(1)?, text: r.get(2)? })
            })?
            .collect::<rusqlite::Result<Vec<_>>>()?;
        if verses.is_empty() {
            return Err(Error::NotFound);
        }
        Ok(Chapter { bible, book, number, verses })
    }
}

impl Transaction<'_> {
    /// Salva una Bibbia. `progress` riceve i libri già salvati: se risponde
    /// `false` ci si ferma e il risultato è `None`.
    pub fn add_bible(
        &self,
        bible: &NewBible,
        progress: &mut dyn FnMut(usize) -> bool,
    ) -> Result<Option<i64>> {
        let name = normalize(&bible.name).trim().to_owned();
        if name.is_empty() {
            return Err(Error::EmptyName);
        }
        self.execute(
            "INSERT INTO bibles (name, abbreviation, language, source_file)
             VALUES (?1, ?2, ?3, ?4)",
            params![name, bible.abbreviation.trim(), bible.language, bible.source_file],
        )?;
        let id = self.last_insert_rowid();
        let mut add_book = self.prepare_cached(
            "INSERT INTO bible_books (bible_id, code, name, abbreviation, book_group, position)
             VALUES (?1, ?2, ?3, ?4, ?5, ?6)",
        )?;
        let mut add_verse = self.prepare_cached(
            "INSERT INTO bible_verses (book_id, chapter, verse, last_verse, text)
             VALUES (?1, ?2, ?3, ?4, ?5)",
        )?;
        for (position, book) in (0u32..).zip(&bible.books) {
            if !progress(position as usize) {
                return Ok(None);
            }
            let book_id = add_book.insert(params![
                id,
                book.code,
                book.name,
                book.abbreviation,
                book.group.map(BookGroup::key),
                position,
            ])?;
            for v in &book.verses {
                add_verse.execute(params![book_id, v.chapter, v.number, v.last, v.text])?;
            }
        }
        Ok(progress(bible.books.len()).then_some(id))
    }
}

fn read_book(r: &Row) -> rusqlite::Result<BibleBook> {
    let group: Option<String> = r.get(5)?;
    let chapters: Option<String> = r.get(6)?;
    Ok(BibleBook {
        id: r.get(0)?,
        bible_id: r.get(1)?,
        code: r.get(2)?,
        name: r.get(3)?,
        abbreviation: r.get(4)?,
        group: group.as_deref().and_then(BookGroup::from_key),
        chapters: chapters
            .iter()
            .flat_map(|c| c.split(','))
            .filter_map(|c| c.parse().ok())
            .collect(),
    })
}
