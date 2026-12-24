//! OpenSong: XML con dentro un testo semplice, dove il primo carattere di ogni
//! riga dice cos'è.

use super::section::{Section, arrange};
use super::{SongFile, clean_line};
use crate::xml::{Token, Xml};
use crate::{Format, ReadError};

pub fn read(source: &str, stem: &str) -> Result<SongFile, ReadError> {
    let mut xml = Xml::new(source);
    xml.root()?;
    let (mut title, mut author) = (String::new(), String::new());
    let (mut order, mut lyrics) = (String::new(), String::new());
    loop {
        match xml.next()? {
            Token::Open(tag) => match tag.name.as_str() {
                "title" => title = xml.line()?,
                "author" => author = xml.line()?,
                "presentation" => order = xml.line()?,
                "lyrics" => lyrics = xml.text()?,
                _ => xml.skip()?,
            },
            Token::End => break,
            _ => {}
        }
    }
    let mut notes = Vec::new();
    let text = arrange(&sections(&lyrics), &order, &mut notes);
    let mut song = SongFile::new(Format::OpenSong, &title, &author, &text, stem)?;
    song.notes = notes;
    Ok(song)
}

fn sections(lyrics: &str) -> Vec<Section> {
    let mut sections = vec![Section::default()];
    // Da qui in poi le righe numerate appartengono a questa intestazione.
    let mut header = String::new();
    let mut start = 0;

    for line in lyrics.lines() {
        let trimmed = line.trim();
        if let Some(name) = trimmed.strip_prefix('[').and_then(|l| l.strip_suffix(']')) {
            header = name.trim().to_owned();
            start = sections.len();
            sections.push(Section { name: header.clone(), slides: Vec::new() });
            continue;
        }
        let first = line.chars().next();
        match first {
            // Accordi, commenti e interruzioni di stampa.
            Some('.' | ';' | '-') => continue,
            Some(digit @ '1'..='9') => {
                // `1Prima strofa` e `2Seconda strofa` sotto la stessa intestazione.
                let name = match header.as_str() {
                    "" => format!("V{digit}"),
                    h if h.ends_with(|c: char| c.is_ascii_digit()) => h.to_owned(),
                    h => format!("{h}{digit}"),
                };
                let index = match sections[start..].iter().position(|s| s.name == name) {
                    Some(i) => start + i,
                    None => {
                        sections.push(Section { name, slides: Vec::new() });
                        sections.len() - 1
                    }
                };
                add(&mut sections[index], &line[1..]);
            }
            _ if trimmed.is_empty() => {
                if let Some(section) = sections.last_mut() {
                    section.slides.push(Vec::new());
                }
            }
            _ => add(sections.last_mut().unwrap(), line),
        }
    }
    sections
}

/// `||` divide due slide, `|` due righe, `_` allunga una sillaba.
fn add(section: &mut Section, line: &str) {
    for (i, part) in line.replace('_', "").split("||").enumerate() {
        if i > 0 || section.slides.is_empty() {
            section.slides.push(Vec::new());
        }
        let lines = part.split('|').map(clean_line).filter(|l| !l.is_empty());
        section.slides.last_mut().unwrap().extend(lines);
    }
}
