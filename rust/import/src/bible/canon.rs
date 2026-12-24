//! Riconduce ogni libro a un codice standard.

use std::collections::HashMap;
use std::sync::LazyLock;

use presenter_core::{Book, CANON, fold};

/// Tutto ciò che il file dice su un libro.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct RawName {
    /// Codice USFM o sigla OSIS.
    pub code: Option<String>,
    /// Numero da 1 a 66 nel canone consueto.
    pub number: Option<u32>,
    /// Nomi e sigle, dal migliore.
    pub names: Vec<String>,
}

impl RawName {
    /// Il nome da mostrare. Titoli come "Il primo libro di Mosè, detto Genesi"
    /// sono troppo lunghi per un elenco.
    pub fn best(&self) -> Option<&str> {
        self.names.iter().map(|n| n.trim()).find(|n| (3..=24).contains(&n.chars().count()))
    }
}

/// Un nome senza accenti, spazi e punti: "1° Samuele" e "1 samuele" sono uguali.
fn key(name: &str) -> String {
    fold(name).chars().filter(|c| c.is_alphanumeric() && !matches!(c, 'º' | 'ª')).collect()
}

static BY_NAME: LazyLock<HashMap<String, &'static Book>> = LazyLock::new(|| {
    let mut map = HashMap::new();
    for book in CANON {
        let names = [book.name, book.abbreviation, book.osis, book.code];
        for name in names.iter().chain(book.aliases) {
            map.insert(key(name), book);
        }
    }
    map
});

fn by_name(raw: &RawName) -> Option<&'static Book> {
    raw.code.iter().chain(&raw.names).find_map(|n| BY_NAME.get(&key(n)).copied())
}

/// Il libro di ognuno, o `None` se non si riconosce. Due libri non prendono mai
/// lo stesso codice.
pub fn resolve(raw: &[&RawName]) -> Vec<Option<&'static Book>> {
    let mut found: Vec<Option<&'static Book>> = raw.iter().map(|r| by_name(r)).collect();

    // Il numero vale solo se in tutto il file va d'accordo con i nomi: alcune
    // Bibbie numerano i libri secondo il proprio canone.
    let numbered = |r: &RawName| r.number.and_then(|n| CANON[..66].get(n.checked_sub(1)? as usize));
    let trusted = raw
        .iter()
        .zip(&found)
        .all(|(r, f)| !matches!((numbered(r), f), (Some(a), Some(b)) if a.code != b.code));
    if trusted {
        for (r, f) in raw.iter().zip(&mut found) {
            *f = f.or_else(|| numbered(r));
        }
    }

    // Nomi in una lingua sconosciuta, senza numeri: se i libri sono 66 e quelli
    // riconosciuti stanno al loro posto, anche gli altri ci stanno.
    let start = match raw.len() {
        66 => Some(0),
        27 => Some(39),
        39 => Some(0),
        _ => None,
    };
    if let Some(start) = start {
        let in_place = |(i, f): (usize, &Option<&'static Book>)| {
            f.is_none_or(|b| b.code == CANON[start + i].code)
        };
        let recognized = found.iter().flatten().count();
        if recognized > 0 && found.iter().enumerate().all(in_place) {
            for (i, f) in found.iter_mut().enumerate() {
                *f = Some(&CANON[start + i]);
            }
        }
    }

    let mut used: Vec<&str> = Vec::new();
    for f in &mut found {
        match f {
            Some(book) if used.contains(&book.code) => *f = None,
            Some(book) => used.push(book.code),
            None => {}
        }
    }
    found
}

#[cfg(test)]
mod tests {
    use super::*;

    fn codes(raw: &[RawName]) -> Vec<&'static str> {
        let raw: Vec<&RawName> = raw.iter().collect();
        resolve(&raw).into_iter().map(|b| b.map_or("", |b| b.code)).collect()
    }

    fn named(name: &str) -> RawName {
        RawName { names: vec![name.into()], ..Default::default() }
    }

    fn both(number: u32, name: &str) -> RawName {
        RawName { number: Some(number), ..named(name) }
    }

    #[test]
    fn names_in_many_forms() {
        for (name, code) in [
            ("Genesi", "GEN"),
            ("GENESIS", "GEN"),
            ("1° Samuele", "1SA"),
            ("I Corinzi", "1CO"),
            ("Ap.", "REV"),
            ("Cantico dei Cantici", "SNG"),
            ("giosue", "JOS"),
            ("Ecclesiastico", "SIR"),
            ("Boh", ""),
        ] {
            assert_eq!(codes(&[named(name)]), [code], "{name}");
        }
        assert_eq!(codes(&[named("Genesi"), named("Genesis")]), ["GEN", ""], "un codice, un libro");
    }

    #[test]
    fn numbers_help_when_names_are_missing() {
        assert_eq!(
            codes(&[both(1, "Zanafilla"), both(43, "Gjoni"), both(90, "Altro")]),
            ["GEN", "JHN", ""]
        );
    }

    #[test]
    fn a_different_numbering_is_not_trusted() {
        // Qui il 17 è Tobia: il 18 non può essere Giobbe.
        assert_eq!(
            codes(&[both(1, "Genesi"), both(17, "Tobia"), both(18, "???")]),
            ["GEN", "TOB", ""]
        );
    }

    #[test]
    fn position_works_for_unknown_languages() {
        let mut raw: Vec<_> = (0..66).map(|i| named(&format!("Libër {i}"))).collect();
        assert!(codes(&raw).iter().all(|c| c.is_empty()));
        raw[18] = named("Psalms");
        assert_eq!(codes(&raw)[42], "JHN");
        raw[18] = named("John");
        assert_eq!(codes(&raw).iter().filter(|c| !c.is_empty()).count(), 1);
    }
}
