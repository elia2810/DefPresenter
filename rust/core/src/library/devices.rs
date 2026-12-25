use std::time::{SystemTime, UNIX_EPOCH};

use rusqlite::params;

use super::Library;
use crate::{Error, Result};

/// Un telefono che può comandare. Chi segue soltanto non viene ricordato.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Device {
    pub id: String,
    pub name: String,
    /// `phone` o `tablet`.
    pub kind: String,
    /// L'impronta del token. Il token vero lo conosce solo il telefono.
    pub token_hash: String,
}

impl Library {
    /// I telefoni autorizzati, per nome.
    pub fn devices(&self) -> Result<Vec<Device>> {
        let mut statement = self.connection.prepare_cached(
            "SELECT id, name, kind, token_hash FROM devices
             WHERE permission = 'controller' AND token_hash IS NOT NULL
             ORDER BY name COLLATE NOCASE, id",
        )?;
        let devices = statement.query_map([], |r| {
            Ok(Device { id: r.get(0)?, name: r.get(1)?, kind: r.get(2)?, token_hash: r.get(3)? })
        })?;
        Ok(devices.collect::<rusqlite::Result<_>>()?)
    }

    /// Autorizza un telefono. Se lo era già, il token di prima non vale più.
    pub fn authorize_device(&mut self, device: &Device) -> Result<()> {
        self.write(|t| {
            t.execute(
                "INSERT INTO devices (id, name, kind, permission, token_hash, last_seen)
                 VALUES (?1, ?2, ?3, 'controller', ?4, ?5)
                 ON CONFLICT (id) DO UPDATE SET name = ?2, kind = ?3,
                     permission = 'controller', token_hash = ?4, last_seen = ?5",
                params![device.id, device.name, device.kind, device.token_hash, now()],
            )?;
            Ok(())
        })
    }

    /// Un telefono autorizzato si è collegato, forse con un nome nuovo.
    pub fn device_seen(&mut self, id: &str, name: &str) -> Result<()> {
        self.write(|t| {
            let sql = "UPDATE devices SET name = ?2, last_seen = ?3 WHERE id = ?1";
            match t.execute(sql, params![id, name, now()])? {
                0 => Err(Error::NotFound),
                _ => Ok(()),
            }
        })
    }

    /// Toglie il permesso: il token non vale più.
    pub fn forget_device(&mut self, id: &str) -> Result<()> {
        self.write(|t| {
            t.execute("DELETE FROM devices WHERE id = ?1", [id])?;
            Ok(())
        })
    }
}

fn now() -> i64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map_or(0, |d| d.as_millis() as i64)
}
