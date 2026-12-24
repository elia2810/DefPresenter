//! Pulizia e confronto dei testi.

use unicode_normalization::UnicodeNormalization;
use unicode_normalization::char::is_combining_mark;

/// Riduce un testo alla forma usata per confronti e ordine alfabetico: senza
/// accenti, minuscole, con spazi singoli.
pub fn fold(text: &str) -> String {
    let plain: String =
        text.nfd().filter(|c| !is_combining_mark(*c)).flat_map(char::to_lowercase).collect();
    plain.split_whitespace().collect::<Vec<_>>().join(" ")
}

/// Prepara un testo prima di salvarlo: accenti composti, a capo uniformi,
/// niente spazi in fondo alle righe né righe vuote all'inizio e alla fine.
///
/// Non cambia mai le slide che si ricavano dal testo.
pub fn normalize(text: &str) -> String {
    let text = unify_newlines(text.trim_start_matches('\u{feff}'));
    let composed: String = text.nfc().collect();
    let lines: Vec<&str> = composed.split('\n').map(str::trim_end).collect();
    lines.join("\n").trim_matches('\n').to_owned()
}

pub(crate) fn unify_newlines(text: &str) -> String {
    text.replace("\r\n", "\n").replace('\r', "\n")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn fold_ignores_accents_case_and_spaces() {
        assert_eq!(fold("  Perché\tCOSÌ  "), "perche cosi");
        assert_eq!(fold("cosi\u{300}"), fold("così"));
    }

    #[test]
    fn normalize_cleans_without_touching_the_content() {
        assert_eq!(normalize("\u{feff}\r\n\r\nuno  \r\ndue\r\n"), "uno\ndue");
        assert_eq!(normalize("cosi\u{300}"), "così");
        assert_eq!(normalize("  rientro"), "  rientro");
    }
}
