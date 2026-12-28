//! La scaletta: i canti scelti per un incontro, in ordine.

use super::{Library, SongSummary};
use crate::Result;

impl Library {
    pub fn setlist(&self) -> Result<Vec<SongSummary>> {
        let mut statement = self.connection.prepare_cached(
            "SELECT s.id, s.title, s.author FROM setlist JOIN songs s ON s.id = setlist.song_id
             ORDER BY setlist.position",
        )?;
        let songs = statement.query_map([], |r| {
            Ok(SongSummary { id: r.get(0)?, title: r.get(1)?, author: r.get(2)? })
        })?;
        Ok(songs.collect::<rusqlite::Result<_>>()?)
    }

    /// Sostituisce tutta la scaletta. Un canto ripetuto conta una volta sola, e
    /// uno che non c'è più si salta.
    pub fn set_setlist(&mut self, songs: &[i64]) -> Result<()> {
        self.write(|t| {
            t.execute("DELETE FROM setlist", [])?;
            for (position, song) in songs.iter().enumerate() {
                t.execute(
                    "INSERT OR IGNORE INTO setlist (song_id, position)
                     SELECT id, ?2 FROM songs WHERE id = ?1",
                    [*song, position as i64],
                )?;
            }
            Ok(())
        })
    }
}
