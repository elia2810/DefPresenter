//! Lettori delle Bibbie. Tutti raccontano ciò che trovano a un [`Builder`],
//! che mette in ordine libri e versetti.

mod beblia;
mod canon;
mod opensong;
mod osis;
mod usfx;
mod zefania;

use std::collections::HashMap;
use std::fmt;

use presenter_core::{NewBible, NewBook, NewVerse};

use crate::xml::Xml;
use crate::{Format, ReadError};
use canon::RawName;

/// Una Bibbia letta da un file, con ciò che c'è da sapere prima di salvarla.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct BibleFile {
    pub format: Format,
    pub bible: NewBible,
    pub problems: Vec<BibleProblem>,
}

impl BibleFile {
    pub fn book_count(&self) -> usize {
        self.bible.books.len()
    }

    pub fn chapter_count(&self) -> usize {
        self.bible.books.iter().map(|b| chapters(&b.verses).len()).sum()
    }

    pub fn verse_count(&self) -> usize {
        self.bible
            .books
            .iter()
            .flat_map(|b| &b.verses)
            .map(|v| (v.last - v.number + 1) as usize)
            .sum()
    }
}

/// Niente di tutto questo impedisce l'importazione.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum BibleProblem {
    /// Entrano lo stesso, in fondo all'elenco.
    UnknownBooks(Vec<String>),
    /// Restano vuoti e non si possono proiettare.
    EmptyVerses(Vec<String>),
    /// Numeri saltati. In molte traduzioni è voluto.
    MissingVerses(Vec<String>),
    /// Testo senza un numero di versetto valido: non può entrare.
    UnnumberedVerses(usize),
}

impl BibleProblem {
    /// Cosa comporta, in parole semplici.
    pub fn consequence(&self) -> &'static str {
        match self {
            Self::UnknownBooks(b) if b.len() == 1 => "Entra lo stesso, in fondo all'elenco",
            Self::UnknownBooks(_) => "Entrano lo stesso, in fondo all'elenco",
            Self::EmptyVerses(v) if v.len() == 1 => "Resta vuoto e non si può proiettare",
            Self::EmptyVerses(_) => "Restano vuoti e non si possono proiettare",
            Self::MissingVerses(_) => "In molte traduzioni è normale",
            Self::UnnumberedVerses(_) => "Il resto del testo entra normalmente",
        }
    }
}

impl fmt::Display for BibleProblem {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        let list = |f: &mut fmt::Formatter, one: &str, many: &str, items: &[String]| {
            let shown = items.iter().take(5).map(String::as_str).collect::<Vec<_>>().join(", ");
            let more = if items.len() > 5 { "…" } else { "" };
            match items.len() {
                1 => write!(f, "Un {one}: {shown}"),
                n => write!(f, "{n} {many}: {shown}{more}"),
            }
        };
        match self {
            Self::UnknownBooks(b) => list(f, "libro non riconosciuto", "libri non riconosciuti", b),
            Self::EmptyVerses(v) => list(f, "versetto senza testo", "versetti senza testo", v),
            Self::MissingVerses(v) => list(f, "versetto mancante", "versetti mancanti", v),
            Self::UnnumberedVerses(1) => f.write_str("Un versetto senza numero, non è entrato"),
            Self::UnnumberedVerses(n) => write!(f, "{n} versetti senza numero, non sono entrati"),
        }
    }
}

pub fn read(format: Format, text: &str, file: &str, stem: &str) -> Result<BibleFile, ReadError> {
    let mut xml = Xml::new(text);
    let mut builder = Builder::default();
    match format {
        Format::Zefania => zefania::read(&mut xml, &mut builder)?,
        Format::Osis => osis::read(&mut xml, &mut builder)?,
        Format::OpenSongBible => opensong::read(&mut xml, &mut builder)?,
        Format::Beblia => beblia::read(&mut xml, &mut builder)?,
        Format::Usfx => usfx::read(&mut xml, &mut builder)?,
        _ => return Err(ReadError::UnknownFormat),
    }
    builder.finish(format, file, stem)
}

#[derive(Default)]
struct RawBook {
    name: RawName,
    verses: Vec<NewVerse>,
    /// Dove sta ogni versetto in `verses`, per capitolo e numero.
    known: HashMap<(u32, u32), usize>,
}

#[derive(Default)]
struct Builder {
    pub title: String,
    pub abbreviation: String,
    pub language: String,
    books: Vec<RawBook>,
    chapter: u32,
    /// Posizione del versetto aperto nell'ultimo libro.
    open: Option<usize>,
    /// Quanto testo c'era già quando si è aperto, se il versetto era diviso.
    start: usize,
    unnumbered: usize,
    /// Un pezzo appena saltato può aver lasciato uno spazio di troppo.
    gap: bool,
}

impl Builder {
    fn begin_book(&mut self, name: RawName) {
        self.end_verse();
        self.chapter = 0;
        self.books.push(RawBook { name, ..Default::default() });
    }

    /// Aggiunge un nome al libro aperto, per i formati che lo scrivono dopo.
    fn name_book(&mut self, name: String) {
        if let Some(book) = self.books.last_mut()
            && !name.is_empty()
        {
            book.name.names.push(name);
        }
    }

    fn begin_chapter(&mut self, number: Option<&str>) {
        self.end_verse();
        // Senza numero vale quello dopo l'ultimo.
        self.chapter = number.and_then(leading_number).unwrap_or(self.chapter + 1);
    }

    /// `number` può essere "3", "3-4" oppure "3a".
    fn begin_verse(&mut self, number: Option<&str>) {
        self.end_verse();
        let Some(book) = self.books.last_mut() else { return };
        let Some((first, last)) = number.and_then(verse_range) else {
            self.unnumbered += 1;
            return;
        };
        // I libri di un solo capitolo a volte non lo dichiarano.
        self.chapter = self.chapter.max(1);
        let index = *book.known.entry((self.chapter, first)).or_insert_with(|| {
            book.verses.push(NewVerse {
                chapter: self.chapter,
                number: first,
                last,
                text: String::new(),
            });
            book.verses.len() - 1
        });
        // "3a" e "3b" sono lo stesso versetto: il testo si unisce.
        let verse = &mut book.verses[index];
        verse.last = verse.last.max(last);
        if !verse.text.is_empty() {
            verse.text.push(' ');
        }
        self.start = verse.text.len();
        self.open = Some(index);
        self.gap = false;
    }

    fn end_verse(&mut self) {
        self.open = None;
    }

    fn in_verse(&self) -> bool {
        self.open.is_some()
    }

    /// Vero se da quando si è aperto il versetto è arrivato del testo.
    fn has_text(&self) -> bool {
        let Some(index) = self.open else { return false };
        let Some(book) = self.books.last() else { return false };
        // Togliendo uno spazio di troppo il testo può essersi accorciato.
        let added = book.verses[index].text.get(self.start..).unwrap_or_default();
        !added.trim().is_empty()
    }

    /// Testo del versetto aperto. Fuori dai versetti si ignora.
    fn text(&mut self, text: &str) {
        let Some(index) = self.open else { return };
        let verse = &mut self.books.last_mut().unwrap().verses[index].text;
        if self.gap && text.trim_start().starts_with([',', '.', ';', ':', '!', '?', ')', '»', '”'])
        {
            verse.truncate(verse.trim_end().len());
            verse.push_str(text.trim_start());
        } else {
            verse.push_str(text);
        }
        self.gap &= text.trim().is_empty();
    }

    /// Segnala che qui c'era una nota o un titolo.
    fn skipped(&mut self) {
        self.gap = true;
    }

    fn finish(self, format: Format, file: &str, stem: &str) -> Result<BibleFile, ReadError> {
        let mut raw = self.books;
        for book in &mut raw {
            for verse in &mut book.verses {
                verse.text = verse.text.split_whitespace().collect::<Vec<_>>().join(" ");
            }
            book.verses.sort_by_key(|v| (v.chapter, v.number));
        }
        // Un libro senza neanche una parola non serve a nulla.
        raw.retain(|b| b.verses.iter().any(|v| !v.text.is_empty()));
        if raw.is_empty() {
            return Err(ReadError::NoVerses);
        }

        let names: Vec<&RawName> = raw.iter().map(|b| &b.name).collect();
        let known = canon::resolve(&names);
        let mut books = Vec::new();
        let mut unknown = Vec::new();
        for (index, (book, canonical)) in raw.into_iter().zip(known).enumerate() {
            let written = book.name.best();
            match canonical {
                Some(c) => books.push(NewBook {
                    code: c.code.into(),
                    name: written.unwrap_or(c.name).into(),
                    abbreviation: c.abbreviation.into(),
                    group: Some(c.group),
                    verses: book.verses,
                }),
                None => {
                    let name =
                        written.map_or_else(|| format!("Libro {}", index + 1), str::to_owned);
                    let abbreviation: String =
                        name.chars().filter(|c| c.is_alphanumeric()).take(4).collect();
                    unknown.push(NewBook {
                        name,
                        abbreviation,
                        verses: book.verses,
                        ..Default::default()
                    });
                }
            }
        }

        let mut problems = Vec::new();
        if !unknown.is_empty() {
            problems
                .push(BibleProblem::UnknownBooks(unknown.iter().map(|b| b.name.clone()).collect()));
        }
        books.extend(unknown);
        let empty: Vec<String> = books.iter().flat_map(empty_verses).collect();
        if !empty.is_empty() {
            problems.push(BibleProblem::EmptyVerses(empty));
        }
        let missing: Vec<String> = books.iter().flat_map(missing_verses).collect();
        if !missing.is_empty() {
            problems.push(BibleProblem::MissingVerses(missing));
        }
        if self.unnumbered > 0 {
            problems.push(BibleProblem::UnnumberedVerses(self.unnumbered));
        }

        let line = |s: &str| s.split_whitespace().collect::<Vec<_>>().join(" ");
        let name = if self.title.trim().is_empty() { line(stem) } else { line(&self.title) };
        let abbreviation = match line(&self.abbreviation) {
            a if a.is_empty() || a.chars().count() > 12 => initials(&name),
            a => a,
        };
        let bible = NewBible {
            name,
            abbreviation,
            language: language(&self.language),
            source_file: file.into(),
            books,
        };
        Ok(BibleFile { format, bible, problems })
    }
}

fn empty_verses(book: &NewBook) -> Vec<String> {
    let empty = book.verses.iter().filter(|v| v.text.is_empty());
    empty.map(|v| format!("{} {}:{}", book.name, v.chapter, v.number)).collect()
}

fn missing_verses(book: &NewBook) -> Vec<String> {
    let mut missing = Vec::new();
    let mut expected = (1, 1);
    for v in &book.verses {
        if v.chapter != expected.0 {
            missing.extend((expected.0 + 1..v.chapter).map(|c| format!("{} {c}", book.name)));
            expected = (v.chapter, 1);
        }
        missing.extend((expected.1..v.number).map(|n| format!("{} {}:{n}", book.name, v.chapter)));
        expected.1 = expected.1.max(v.last + 1);
    }
    missing
}

fn chapters(verses: &[NewVerse]) -> Vec<u32> {
    let mut chapters: Vec<u32> = verses.iter().map(|v| v.chapter).collect();
    chapters.dedup();
    chapters
}

fn leading_number(text: &str) -> Option<u32> {
    let text = text.trim();
    let end = text.find(|c: char| !c.is_ascii_digit()).unwrap_or(text.len());
    // Oltre 999 è un errore del file, non un versetto.
    text[..end].parse().ok().filter(|n| (1..1000).contains(n))
}

/// "3" è (3, 3), "3-5" è (3, 5), "3a" è (3, 3).
fn verse_range(text: &str) -> Option<(u32, u32)> {
    let first = leading_number(text)?;
    let last = text.rsplit(['-', '–', ',', ' ']).next().and_then(leading_number).unwrap_or(first);
    Some((first, last.max(first)))
}

/// "Bibbia di Prova" diventa "BDP".
fn initials(name: &str) -> String {
    let words: Vec<&str> =
        name.split(|c: char| !c.is_alphanumeric()).filter(|w| !w.is_empty()).collect();
    match words.as_slice() {
        [word] => word.chars().take(4).collect::<String>().to_uppercase(),
        _ => words
            .iter()
            .take(5)
            .map(|w| {
                if w.chars().all(|c| c.is_ascii_digit()) {
                    *w
                } else {
                    &w[..w.chars().next().unwrap().len_utf8()]
                }
            })
            .collect::<String>()
            .to_uppercase(),
    }
}

fn language(written: &str) -> String {
    let lower = written.trim().to_lowercase();
    let code = lower.split(['-', '_']).next().unwrap_or_default();
    match code {
        "ita" | "italian" | "italiano" => "it",
        "eng" | "english" | "inglese" => "en",
        "fre" | "fra" | "french" | "français" => "fr",
        "ger" | "deu" | "german" | "deutsch" => "de",
        "spa" | "spanish" | "español" => "es",
        "por" | "portuguese" | "português" => "pt",
        "rum" | "ron" | "romanian" => "ro",
        "lat" | "latin" => "la",
        "gre" | "ell" | "grc" | "greek" => "el",
        "heb" | "hebrew" => "he",
        other => other,
    }
    .to_owned()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn verse_numbers() {
        for (text, expected) in [
            ("3", Some((3, 3))),
            (" 12 ", Some((12, 12))),
            ("3-5", Some((3, 5))),
            ("3–5", Some((3, 5))),
            ("3a", Some((3, 3))),
            ("3a-4b", Some((3, 4))),
            ("5-3", Some((5, 5))),
            ("", None),
            ("a", None),
            ("0", None),
            ("12345", None),
        ] {
            assert_eq!(verse_range(text), expected, "{text:?}");
        }
    }

    #[test]
    fn short_names() {
        assert_eq!(initials("Bibbia di Prova"), "BDP");
        assert_eq!(initials("Riveduta 1927"), "R1927");
        assert_eq!(initials("Diodati"), "DIOD");
        assert_eq!(initials("È così"), "ÈC");
    }

    #[test]
    fn languages() {
        assert_eq!(language("ITA"), "it");
        assert_eq!(language("en-US"), "en");
        assert_eq!(language("sq"), "sq");
    }
}
