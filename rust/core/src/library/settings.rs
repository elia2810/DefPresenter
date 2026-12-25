use std::collections::HashMap;

use rusqlite::OptionalExtension;

use super::Library;
use crate::Result;

/// Non entra nelle copie di sicurezza: un altro PC deve avere il suo.
const SERVER_ID: &str = "server_id";

impl Library {
    pub fn settings(&self) -> Result<HashMap<String, String>> {
        let mut statement = self.connection.prepare_cached("SELECT key, value FROM settings")?;
        let settings = statement.query_map([], |r| Ok((r.get(0)?, r.get(1)?)))?;
        Ok(settings.collect::<rusqlite::Result<_>>()?)
    }

    pub fn setting(&self, key: &str) -> Result<Option<String>> {
        Ok(self
            .connection
            .prepare_cached("SELECT value FROM settings WHERE key = ?1")?
            .query_row([key], |r| r.get(0))
            .optional()?)
    }

    /// L'id con cui i telefoni riconoscono questo PC. La prima volta lo
    /// sceglie `new`.
    pub fn server_id(&mut self, new: impl FnOnce() -> String) -> Result<String> {
        if let Some(id) = self.setting(SERVER_ID)? {
            return Ok(id);
        }
        let id = new();
        self.set_setting(SERVER_ID, &id)?;
        Ok(id)
    }

    pub fn set_setting(&mut self, key: &str, value: &str) -> Result<()> {
        self.connection.execute(
            "INSERT INTO settings (key, value) VALUES (?1, ?2)
             ON CONFLICT (key) DO UPDATE SET value = excluded.value",
            [key, value],
        )?;
        Ok(())
    }
}
