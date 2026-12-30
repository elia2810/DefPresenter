//! Quale tema ha un canto. Qui un tema è solo un id: com'è fatto lo sa
//! l'interfaccia, che lo salva nelle impostazioni.

use std::collections::HashMap;

use rusqlite::{OptionalExtension, params};

use super::Library;
use crate::{Error, Result};

impl Library {
    /// Il tema con cui si proietta un canto: il suo, oppure quello della prima
    /// tra le sue categorie che ne ha uno. `None` se vale il tema dei canti.
    pub fn theme_of(&self, song: i64) -> Result<Option<String>> {
        let theme = self
            .connection
            .prepare_cached(
                "SELECT coalesce(theme, (
                     SELECT c.theme FROM song_categories sc
                     JOIN categories c ON c.id = sc.category_id
                     WHERE sc.song_id = songs.id AND c.theme IS NOT NULL
                     ORDER BY c.id LIMIT 1))
                 FROM songs WHERE id = ?1",
            )?
            .query_row([song], |r| r.get(0))
            .optional()?;
        theme.ok_or(Error::NotFound)
    }

    /// Dà un tema a questi canti. Con `None` tornano a quello della categoria.
    pub fn set_song_theme(&mut self, songs: &[i64], theme: Option<&str>) -> Result<()> {
        self.write(|t| {
            for song in songs {
                t.execute("UPDATE songs SET theme = ?2 WHERE id = ?1", params![song, theme])?;
            }
            Ok(())
        })
    }

    pub fn set_category_theme(&mut self, category: i64, theme: Option<&str>) -> Result<()> {
        self.write(|t| {
            let sql = "UPDATE categories SET theme = ?2 WHERE id = ?1";
            match t.execute(sql, params![category, theme])? {
                0 => Err(Error::NotFound),
                _ => Ok(()),
            }
        })
    }

    /// Dà a un canto un aspetto fatto apposta. Con `None` torna a quello del tema.
    pub fn set_song_look(&mut self, song: i64, look: Option<&str>) -> Result<()> {
        let sql = "UPDATE songs SET look = ?2 WHERE id = ?1";
        match self.connection.execute(sql, params![song, look])? {
            0 => Err(Error::NotFound),
            _ => Ok(()),
        }
    }

    /// Gli aspetti fatti apposta: servono a sapere quali immagini e video sono
    /// ancora in uso.
    pub fn song_looks(&self) -> Result<Vec<String>> {
        let mut statement =
            self.connection.prepare_cached("SELECT look FROM songs WHERE look IS NOT NULL")?;
        let looks = statement.query_map([], |r| r.get(0))?;
        Ok(looks.collect::<rusqlite::Result<_>>()?)
    }

    /// Il tema non c'è più: chi lo usava torna a quello solito.
    pub fn forget_theme(&mut self, theme: &str) -> Result<()> {
        self.write(|t| {
            t.execute("UPDATE songs SET theme = NULL WHERE theme = ?1", [theme])?;
            t.execute("UPDATE categories SET theme = NULL WHERE theme = ?1", [theme])?;
            Ok(())
        })
    }

    /// Quanti canti hanno scelto ogni tema.
    pub fn theme_uses(&self) -> Result<HashMap<String, u32>> {
        let mut statement = self.connection.prepare_cached(
            "SELECT theme, count(*) FROM songs WHERE theme IS NOT NULL GROUP BY theme",
        )?;
        let uses = statement.query_map([], |r| Ok((r.get(0)?, r.get(1)?)))?;
        Ok(uses.collect::<rusqlite::Result<_>>()?)
    }

    /// I temi scelti per almeno un canto o una categoria.
    pub fn used_themes(&self) -> Result<Vec<String>> {
        let mut statement = self.connection.prepare_cached(
            "SELECT theme FROM songs WHERE theme IS NOT NULL
             UNION SELECT theme FROM categories WHERE theme IS NOT NULL ORDER BY 1",
        )?;
        let themes = statement.query_map([], |r| r.get(0))?;
        Ok(themes.collect::<rusqlite::Result<_>>()?)
    }
}
