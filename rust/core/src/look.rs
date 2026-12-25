//! Com'è fatto ciò che si vede sul proiettore: stili delle slide e schermo
//! d'attesa.
//!
//! Si scelgono nelle impostazioni e qui sono testi JSON che nessuno interpreta:
//! li legge chi disegna. Stanno nello stato perché chi mostra la slide deve
//! riceverli insieme, senza chiedere altro.

use std::collections::HashMap;

/// Le impostazioni che cambiano ciò che si vede. Dove c'è `None` vale l'aspetto
/// solito.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct Look {
    /// L'elenco degli stili, ognuno con il suo `id`.
    pub styles: Option<String>,
    /// L'id dello stile dei canti e di quello della Bibbia.
    pub songs: Option<String>,
    pub bible: Option<String>,
    /// Cosa si vede quando non si presenta nulla.
    pub idle: Option<String>,
}

impl Look {
    const KEYS: [&str; 4] =
        ["slide_styles", "slide_style_songs", "slide_style_bible", "idle_screen"];

    pub(crate) fn has(key: &str) -> bool {
        Self::KEYS.contains(&key)
    }

    pub(crate) fn from_settings(settings: &HashMap<String, String>) -> Self {
        // Un testo vuoto vale come se non ci fosse.
        let [styles, songs, bible, idle] =
            Self::KEYS.map(|key| settings.get(key).filter(|value| !value.is_empty()).cloned());
        Self { styles, songs, bible, idle }
    }
}
