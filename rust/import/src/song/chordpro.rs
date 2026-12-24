//! ChordPro: gli accordi tra parentesi quadre si tolgono, le direttive tra
//! graffe diventano titolo ed etichette.

use super::section::{is_common, label};
use super::{SongFile, clean_line};
use crate::{Format, ReadError};

/// Direttive che nessun altro testo contiene.
const DIRECTIVES: [&str; 14] = [
    "title",
    "t",
    "subtitle",
    "st",
    "artist",
    "composer",
    "key",
    "capo",
    "soc",
    "sov",
    "start_of_chorus",
    "start_of_verse",
    "comment",
    "c",
];

pub fn matches(text: &str, extension: &str) -> bool {
    matches!(extension, "cho" | "crd" | "chopro" | "chordpro" | "pro")
        || text
            .lines()
            .take(40)
            .filter_map(directive)
            .any(|(name, _)| DIRECTIVES.contains(&name.as_str()))
}

#[derive(Default)]
struct Slides {
    done: Vec<(Option<String>, Vec<String>)>,
    lines: Vec<String>,
    /// Etichetta della parte aperta, come il ritornello.
    part: Option<String>,
    /// Etichetta che vale solo per la prossima slide.
    once: Option<String>,
}

impl Slides {
    fn close(&mut self) {
        if !self.lines.is_empty() {
            let label = self.once.take().or_else(|| self.part.clone());
            self.done.push((label, std::mem::take(&mut self.lines)));
        }
    }
}

pub fn read(text: &str, stem: &str) -> Result<SongFile, ReadError> {
    let (mut title, mut artist, mut composer) = (String::new(), String::new(), String::new());
    let mut slides = Slides::default();
    let mut chorus: Vec<(Option<String>, Vec<String>)> = Vec::new();
    let mut chorus_start = 0;
    let mut verses = 0;
    // Dentro intavolature e griglie non c'è testo.
    let mut hidden = false;

    for line in text.lines() {
        if let Some((name, value)) = directive(line) {
            match name.as_str() {
                "title" | "t" => title = value,
                "artist" => artist = value,
                "composer" | "lyricist" => composer = value,
                "start_of_tab" | "sot" | "start_of_grid" | "sog" | "start_of_abc"
                | "start_of_ly" => hidden = true,
                "end_of_tab" | "eot" | "end_of_grid" | "eog" | "end_of_abc" | "end_of_ly" => {
                    hidden = false;
                }
                "start_of_chorus" | "soc" => {
                    slides.close();
                    chorus_start = slides.done.len();
                    slides.part = Some(named(&value, "Ritornello"));
                }
                "end_of_chorus" | "eoc" => {
                    slides.close();
                    slides.part = None;
                    chorus = slides.done[chorus_start..].to_vec();
                }
                "chorus" => {
                    slides.close();
                    slides.done.extend(chorus.iter().cloned());
                }
                "start_of_verse" | "sov" => {
                    slides.close();
                    verses += 1;
                    slides.part = Some(named(&value, &format!("Strofa {verses}")));
                }
                "start_of_bridge" | "sob" => {
                    slides.close();
                    slides.part = Some(named(&value, "Ponte"));
                }
                "end_of_verse" | "eov" | "end_of_bridge" | "eob" => {
                    slides.close();
                    slides.part = None;
                }
                // Molti scrivono il nome della parte come commento.
                "comment" | "c" | "comment_italic" | "ci" | "comment_box" | "cb"
                    if is_common(&value) =>
                {
                    slides.close();
                    slides.once = Some(label(&value));
                }
                _ => {}
            }
            continue;
        }
        if hidden || line.starts_with('#') {
            continue;
        }
        let trimmed = line.trim();
        if let Some(name) = trimmed.strip_prefix('[').and_then(|l| l.strip_suffix(']'))
            && is_common(name)
        {
            slides.close();
            slides.once = Some(label(name));
            continue;
        }
        let lyrics = clean_line(&without_chords(line));
        if !lyrics.is_empty() {
            slides.lines.push(lyrics);
        } else if trimmed.is_empty() {
            // Una riga di soli accordi invece non divide la slide.
            slides.close();
        }
    }
    slides.close();

    let text: Vec<String> = slides
        .done
        .into_iter()
        .map(|(label, lines)| match label {
            Some(label) => format!("[{label}]\n{}", lines.join("\n")),
            None => lines.join("\n"),
        })
        .collect();
    let author = if artist.is_empty() { composer } else { artist };
    SongFile::new(Format::ChordPro, &title, &author, &text.join("\n\n"), stem)
}

/// `{title: Uno}` diventa ("title", "Uno").
fn directive(line: &str) -> Option<(String, String)> {
    let inner = line.trim().strip_prefix('{')?.strip_suffix('}')?;
    let split = inner.find([':', ' ']).unwrap_or(inner.len());
    let (name, value) = inner.split_at(split);
    let value = value.trim_start_matches([':', ' ']).trim().to_owned();
    Some((name.trim().to_lowercase(), value))
}

/// Il nome scritto nella direttiva, anche come `label="…"`, o quello solito.
fn named(value: &str, usual: &str) -> String {
    let value = value.strip_prefix("label=").unwrap_or(value).trim_matches(['"', '\'']).trim();
    if value.is_empty() { usual.to_owned() } else { label(value) }
}

fn without_chords(line: &str) -> String {
    let mut out = String::with_capacity(line.len());
    let mut rest = line;
    while let Some(start) = rest.find('[') {
        let Some(length) = rest[start..].find(']') else { break };
        out.push_str(&rest[..start]);
        rest = &rest[start + length + 1..];
    }
    out + rest
}
