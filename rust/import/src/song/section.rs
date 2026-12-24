//! Le parti di un canto: come si chiamano e in che ordine si cantano.

use presenter_core::fold;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum Kind {
    Verse,
    Chorus,
    PreChorus,
    Bridge,
    Intro,
    Ending,
    Tag,
}

impl Kind {
    fn label(self) -> &'static str {
        match self {
            Self::Verse => "Strofa",
            Self::Chorus => "Ritornello",
            Self::PreChorus => "Pre-ritornello",
            Self::Bridge => "Ponte",
            Self::Intro => "Intro",
            Self::Ending => "Finale",
            Self::Tag => "Coda",
        }
    }

    fn from_word(word: &str) -> Option<Self> {
        Some(match word {
            "v" | "verse" | "strofa" | "vers" | "strophe" => Self::Verse,
            "c" | "chorus" | "ritornello" | "rit" | "refrain" | "coro" => Self::Chorus,
            "p" | "prechorus" | "pre-chorus" | "pre chorus" | "pre-ritornello"
            | "preritornello" => Self::PreChorus,
            "b" | "bridge" | "ponte" | "special" => Self::Bridge,
            "i" | "intro" | "introduzione" => Self::Intro,
            "e" | "ending" | "finale" | "outro" | "end" => Self::Ending,
            "t" | "tag" | "coda" => Self::Tag,
            _ => return None,
        })
    }
}

/// "v1", "Verse 2", "Ritornello" diventano tipo e numero. `None` se il nome
/// non è tra quelli comuni.
fn parse(name: &str) -> Option<(Kind, String)> {
    let name = fold(name);
    let name = name.trim_end_matches([':', '.']);
    let split = name.find(|c: char| c.is_ascii_digit()).unwrap_or(name.len());
    let (word, number) = name.split_at(split);
    let number = number.trim();
    let plausible = number.chars().all(|c| c.is_ascii_alphanumeric()) && number.len() <= 3;
    plausible.then(|| Kind::from_word(word.trim())).flatten().map(|k| (k, number.to_owned()))
}

/// Vero per nomi come "Chorus" o "Strofa 2". Le sigle no: `[C]` e `[B7]` sono
/// accordi.
pub fn is_common(name: &str) -> bool {
    let letters = name.trim().chars().take_while(|c| c.is_alphabetic()).count();
    letters > 1 && parse(name).is_some()
}

/// L'etichetta italiana. I nomi non comuni restano come sono.
pub fn label(name: &str) -> String {
    match parse(name) {
        Some((kind, number)) if number.is_empty() => kind.label().to_owned(),
        Some((kind, number)) => format!("{} {number}", kind.label()),
        None => name.trim().replace('[', "(").replace(']', ")"),
    }
}

#[derive(Debug, Clone, Default)]
pub struct Section {
    /// Il nome nel file, come "V1" o "chorus".
    pub name: String,
    /// Di solito uno, di più se la parte occupa più slide.
    pub slides: Vec<Vec<String>>,
}

/// Mette in fila le parti nell'ordine in cui si cantano, ripetendole per
/// esteso. Senza un ordine valgono così come sono nel file.
///
/// Una parte che nessuno cita finisce in fondo: meglio di perderla.
pub fn arrange(sections: &[Section], order: &str, notes: &mut Vec<String>) -> String {
    let sections: Vec<&Section> =
        sections.iter().filter(|s| s.slides.iter().any(|l| !l.is_empty())).collect();
    let mut sequence: Vec<usize> = Vec::new();
    let mut unknown: Vec<&str> = Vec::new();
    for name in order.split([' ', ',', ';', '\n', '\t']).filter(|n| !n.is_empty()) {
        let found = find(&sections, name);
        if found.is_empty() && !unknown.contains(&name) {
            unknown.push(name);
        }
        sequence.extend(found);
    }
    if sequence.is_empty() {
        sequence = (0..sections.len()).collect();
    } else {
        if !unknown.is_empty() {
            notes.push(format!("L'ordine cita parti che non ci sono: {}", unknown.join(", ")));
        }
        let left: Vec<usize> = (0..sections.len()).filter(|i| !sequence.contains(i)).collect();
        if !left.is_empty() {
            let names: Vec<String> = left.iter().map(|i| label(&sections[*i].name)).collect();
            notes.push(format!("Non era nell'ordine, è in fondo: {}", names.join(", ")));
            sequence.extend(left);
        }
    }

    // "Ritornello 1" ha senso solo se ce n'è più di uno.
    let alone = |name: &str| {
        let Some((kind, _)) = parse(name) else { return false };
        kind != Kind::Verse
            && sections.iter().filter(|s| parse(&s.name).is_some_and(|(k, _)| k == kind)).count()
                == 1
    };
    let mut slides: Vec<String> = Vec::new();
    for index in sequence {
        let section = sections[index];
        let label = match parse(&section.name) {
            Some((kind, _)) if alone(&section.name) => kind.label().to_owned(),
            _ => label(&section.name),
        };
        for lines in section.slides.iter().filter(|l| !l.is_empty()) {
            let text = lines.join("\n");
            slides.push(if label.is_empty() { text } else { format!("[{label}]\n{text}") });
        }
    }
    slides.join("\n\n")
}

/// "v1" trova "V1", ma anche "V1a" e "V1b"; "c" trova l'unico ritornello.
fn find(sections: &[&Section], name: &str) -> Vec<usize> {
    let all = |matches: &dyn Fn(&str) -> bool| -> Vec<usize> {
        (0..sections.len()).filter(|i| matches(&sections[*i].name)).collect()
    };
    let exact = all(&|s| s.eq_ignore_ascii_case(name));
    if !exact.is_empty() {
        return exact;
    }
    let Some((kind, number)) = parse(name) else { return Vec::new() };
    let parts = all(&|s| {
        parse(s).is_some_and(|(k, n)| {
            k == kind && n.trim_end_matches(|c: char| c.is_ascii_alphabetic()) == number
        })
    });
    if !parts.is_empty() {
        return parts;
    }
    let same_kind = all(&|s| parse(s).is_some_and(|(k, _)| k == kind));
    let generic = number.is_empty() || number == "1";
    if generic && same_kind.len() == 1 { same_kind } else { Vec::new() }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn section(name: &str, text: &str) -> Section {
        Section { name: name.into(), slides: vec![vec![text.into()]] }
    }

    #[test]
    fn labels_in_italian() {
        for (name, expected) in [
            ("v1", "Strofa 1"),
            ("V2b", "Strofa 2b"),
            ("Verse 3", "Strofa 3"),
            ("Chorus", "Ritornello"),
            ("c2", "Ritornello 2"),
            ("Pre-Chorus", "Pre-ritornello"),
            ("bridge:", "Ponte"),
            ("Canone a tre voci", "Canone a tre voci"),
            ("a [b]", "a (b)"),
        ] {
            assert_eq!(label(name), expected);
        }
        assert!(is_common("Chorus") && !is_common("C") && !is_common("Sol"));
        assert!(!is_common("B7") && !is_common("v1") && is_common("Verse 2"));
    }

    #[test]
    fn repeats_follow_the_order() {
        let sections = [section("V1", "uno"), section("C1", "rit"), section("V2", "due")];
        let mut notes = Vec::new();
        assert_eq!(
            arrange(&sections, "V1 C V2 C", &mut notes),
            "[Strofa 1]\nuno\n\n[Ritornello]\nrit\n\n[Strofa 2]\ndue\n\n[Ritornello]\nrit"
        );
        assert!(notes.is_empty());
    }

    #[test]
    fn nothing_gets_lost() {
        let sections = [section("V1", "uno"), section("B", "ponte")];
        let mut notes = Vec::new();
        let text = arrange(&sections, "V1 V9", &mut notes);
        assert_eq!(text, "[Strofa 1]\nuno\n\n[Ponte]\nponte");
        assert_eq!(notes.len(), 2);
    }

    #[test]
    fn parts_of_a_verse_stay_together() {
        let sections = [section("v1a", "a"), section("v1b", "b"), section("v2", "c")];
        let text = arrange(&sections, "v1 v2", &mut Vec::new());
        assert_eq!(text, "[Strofa 1a]\na\n\n[Strofa 1b]\nb\n\n[Strofa 2]\nc");
    }
}
