//! Dal testo alle slide. È l'unica funzione che lo fa: regia, proiettore,
//! telefoni e anteprime la usano tutti.

use crate::text::unify_newlines;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Slide {
    /// "Strofa 1", "Ritornello", "Versetto 3" oppure "Slide 2".
    pub label: String,
    pub text: String,
    /// Per i versetti, per esempio "Giovanni 3:16".
    pub reference: Option<String>,
}

/// Divide il testo di un canto.
///
/// - Una o più righe vuote, anche con soli spazi, separano due slide.
/// - Una prima riga come `[Ritornello]` dà il nome alla slide e non si proietta.
/// - Un'etichetta da sola passa alla slide dopo.
pub fn split_slides(text: &str) -> Vec<Slide> {
    let text = unify_newlines(text);
    let mut slides: Vec<Slide> = Vec::new();
    let mut label: Option<String> = None;
    let mut lines: Vec<&str> = Vec::new();

    // La riga vuota finale chiude l'ultima slide.
    for line in text.trim_start_matches('\u{feff}').split('\n').chain([""]) {
        if !line.trim().is_empty() {
            match parse_label(line) {
                Some(name) if lines.is_empty() => label = Some(name.to_owned()),
                _ => lines.push(line.trim_end()),
            }
        } else if !lines.is_empty() {
            let number = slides.len() + 1;
            slides.push(Slide {
                label: label.take().unwrap_or_else(|| format!("Slide {number}")),
                text: lines.join("\n"),
                reference: None,
            });
            lines.clear();
        }
    }
    slides
}

fn parse_label(line: &str) -> Option<&str> {
    let name = line.trim().strip_prefix('[')?.strip_suffix(']')?.trim();
    (!name.is_empty() && !name.contains(['[', ']'])).then_some(name)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn split(text: &str) -> Vec<(String, String)> {
        split_slides(text).into_iter().map(|s| (s.label, s.text)).collect()
    }

    fn pairs(expected: &[(&str, &str)]) -> Vec<(String, String)> {
        expected.iter().map(|(a, b)| (a.to_string(), b.to_string())).collect()
    }

    #[test]
    fn example_from_the_plan() {
        let text = "[Strofa 1]\nPrima riga\nSeconda riga\n\n[Ritornello]\nTerza riga\nQuarta riga\n\nQuinta riga\n";
        assert_eq!(
            split(text),
            pairs(&[
                ("Strofa 1", "Prima riga\nSeconda riga"),
                ("Ritornello", "Terza riga\nQuarta riga"),
                ("Slide 3", "Quinta riga"),
            ])
        );
    }

    #[test]
    fn many_blank_lines_make_one_break() {
        let expected = pairs(&[("Slide 1", "uno"), ("Slide 2", "due")]);
        assert_eq!(split("uno\n\n\n\ndue"), expected);
        assert_eq!(split("\n\n\nuno\n\ndue\n\n\n"), expected);
    }

    #[test]
    fn lines_with_only_spaces_count_as_blank() {
        let expected = pairs(&[("Slide 1", "uno"), ("Slide 2", "due")]);
        assert_eq!(split("uno\n   \n\t\ndue"), expected);
        assert_eq!(split("uno\n\u{a0}\ndue"), expected);
    }

    #[test]
    fn every_kind_of_newline() {
        let expected = pairs(&[("Slide 1", "uno\ndue"), ("Slide 2", "tre")]);
        assert_eq!(split("uno\r\ndue\r\n\r\ntre"), expected);
        assert_eq!(split("uno\rdue\r\rtre"), expected);
    }

    #[test]
    fn a_label_alone_moves_to_the_next_slide() {
        assert_eq!(
            split("[Ritornello]\n\nuno\n\ndue"),
            pairs(&[("Ritornello", "uno"), ("Slide 2", "due")])
        );
        assert_eq!(split("[Prima]\n\n[Seconda]\nuno"), pairs(&[("Seconda", "uno")]));
        assert_eq!(split("uno\n\n[Coda]"), pairs(&[("Slide 1", "uno")]));
    }

    #[test]
    fn brackets_inside_the_text_are_not_labels() {
        assert_eq!(split("uno\n[due]"), pairs(&[("Slide 1", "uno\n[due]")]));
        assert_eq!(split("[uno] due"), pairs(&[("Slide 1", "[uno] due")]));
        assert_eq!(split("[]\nuno"), pairs(&[("Slide 1", "[]\nuno")]));
        assert_eq!(split("[a] [b]"), pairs(&[("Slide 1", "[a] [b]")]));
    }

    #[test]
    fn empty_text_has_no_slides() {
        assert!(split("").is_empty());
        assert!(split(" \n\n\t\n").is_empty());
        assert!(split("[Strofa 1]").is_empty());
    }

    #[test]
    fn normalizing_does_not_change_the_slides() {
        let text = "\r\n[A]  \r\nuno  \r\n \r\n\r\ndue\r\n";
        assert_eq!(split(text), split(&crate::normalize(text)));
    }
}
