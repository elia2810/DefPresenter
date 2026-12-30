//! Com'è fatto ciò che si vede sul proiettore: temi delle slide e schermo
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
    /// L'elenco dei temi, ognuno con il suo `id`. La chiave si chiama ancora
    /// come nella 0.3, quando erano stili: così chi aggiorna li ritrova.
    pub themes: Option<String>,
    /// L'id del tema dei canti e di quello della Bibbia.
    pub songs: Option<String>,
    pub bible: Option<String>,
    /// Cosa si vede quando non si presenta nulla.
    pub idle: Option<String>,
    /// L'elenco degli output: dove si vedono le slide, e con quali temi.
    pub outputs: Option<String>,
    /// Gli id dei temi scelti per qualche canto o categoria: chi rispecchia il
    /// proiettore ne prepara gli sfondi prima che servano.
    pub used: Vec<String>,
}

impl Look {
    const KEYS: [&str; 5] =
        ["slide_styles", "slide_style_songs", "slide_style_bible", "idle_screen", "outputs"];

    pub(crate) fn has(key: &str) -> bool {
        Self::KEYS.contains(&key)
    }

    pub(crate) fn new(settings: &HashMap<String, String>, used: Vec<String>) -> Self {
        // Un testo vuoto vale come se non ci fosse.
        let [themes, songs, bible, idle, outputs] =
            Self::KEYS.map(|key| settings.get(key).filter(|value| !value.is_empty()).cloned());
        Self { themes, songs, bible, idle, outputs, used }
    }
}
