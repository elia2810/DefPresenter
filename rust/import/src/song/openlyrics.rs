//! OpenLyrics: ogni `<verse>` diventa una slide con la sua etichetta.

use super::section::{Section, arrange};
use super::{SongFile, clean_line};
use crate::xml::{Token, Xml};
use crate::{Format, ReadError};

pub fn read(source: &str, stem: &str) -> Result<SongFile, ReadError> {
    let mut xml = Xml::new(source);
    xml.root()?;
    let (mut title, mut order) = (String::new(), String::new());
    let mut authors: Vec<String> = Vec::new();
    let mut sections: Vec<Section> = Vec::new();
    let mut language: Option<Option<String>> = None;
    let mut translations = false;

    loop {
        match xml.next()? {
            Token::Open(tag) => match tag.name.as_str() {
                "title" if title.is_empty() => title = xml.line()?,
                "author" => {
                    let author = xml.line()?;
                    if !author.is_empty() && !authors.contains(&author) {
                        authors.push(author);
                    }
                }
                "verseorder" => order = xml.line()?,
                "verse" => {
                    let lang = tag.get("lang").map(str::to_lowercase);
                    let name = tag.get("name").unwrap_or_default().to_owned();
                    let lines = verse(&mut xml)?;
                    // Le traduzioni ripetono le stesse strofe: resta la prima lingua.
                    if *language.get_or_insert_with(|| lang.clone()) != lang {
                        translations = true;
                        continue;
                    }
                    sections.push(Section { name, slides: vec![lines] });
                }
                _ => {}
            },
            Token::End => break,
            _ => {}
        }
    }

    let mut notes = Vec::new();
    if translations {
        notes.push("Il canto è in più lingue: è entrata solo la prima".to_owned());
    }
    let text = arrange(&sections, &order, &mut notes);
    let mut song = SongFile::new(Format::OpenLyrics, &title, &authors.join(", "), &text, stem)?;
    song.notes = notes;
    Ok(song)
}

fn verse(xml: &mut Xml) -> Result<Vec<String>, ReadError> {
    let end = xml.depth() - 1;
    let mut text = String::new();
    while xml.depth() > end {
        match xml.next()? {
            Token::Open(tag) => match tag.name.as_str() {
                "br" => text.push('\n'),
                "comment" => xml.skip()?,
                // Dentro `<chord>` può esserci il testo cantato su quell'accordo.
                _ => {}
            },
            Token::Close(name) if name == "lines" || name == "line" => text.push('\n'),
            // Gli a capo del file non contano: valgono solo i `<br/>`.
            Token::Text(t) => text.push_str(&t.replace(['\n', '\r', '\t'], " ")),
            _ => {}
        }
    }
    Ok(text.split('\n').map(clean_line).filter(|l| !l.is_empty()).collect())
}
