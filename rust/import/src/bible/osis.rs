//! `<osis>`, `<div type="book" osisID>`, `<verse osisID="Gen.1.1">`.
//!
//! Capitoli e versetti possono racchiudere il testo, oppure essere solo segni di
//! inizio (`sID`) e fine (`eID`).

use super::Builder;
use super::canon::RawName;
use crate::ReadError;
use crate::xml::{Tag, Token, Xml};

pub fn read(xml: &mut Xml, bible: &mut Builder) -> Result<(), ReadError> {
    xml.root()?;
    // A che profondità si chiude il versetto aperto, se racchiude il testo.
    let mut container: Option<usize> = None;
    let mut before_first_chapter = false;
    loop {
        match xml.next()? {
            Token::Open(tag) => match tag.name.as_str() {
                "osistext" => bible.language = tag.get("lang").unwrap_or_default().into(),
                "header" => header(xml, bible)?,
                "div" if tag.get("type") == Some("book") => {
                    before_first_chapter = true;
                    bible.begin_book(RawName {
                        code: tag.get("osisID").map(str::to_owned),
                        ..Default::default()
                    });
                }
                "chapter" if tag.get("eID").is_none() => {
                    before_first_chapter = false;
                    bible.begin_chapter(part(&tag, 1).as_deref().or(tag.get("n")));
                }
                "verse" if tag.get("eID").is_some() => bible.end_verse(),
                "verse" => {
                    before_first_chapter = false;
                    // Se il capitolo non è segnato, sta nel riferimento.
                    if let Some(chapter) = part(&tag, 1)
                        && chapter.parse() != Ok(bible.chapter)
                    {
                        bible.begin_chapter(Some(&chapter));
                    }
                    bible.begin_verse(verse_number(&tag).as_deref().or(tag.get("n")));
                    if tag.get("sID").is_none() {
                        container = Some(xml.depth());
                    }
                }
                "title" => {
                    let short = tag.get("short").map(str::to_owned);
                    let text = xml.line()?;
                    if before_first_chapter {
                        bible.name_book(short.unwrap_or_default());
                        bible.name_book(text);
                    }
                    bible.skipped();
                }
                "note" | "reference" | "figure" | "index" => {
                    xml.skip()?;
                    bible.skipped();
                }
                "lb" | "l" | "lg" | "p" | "milestone" | "item" => bible.text(" "),
                _ => {}
            },
            Token::Close(_) if container == Some(xml.depth() + 1) => {
                container = None;
                bible.end_verse();
            }
            Token::Text(text) => bible.text(&text),
            Token::End => return Ok(()),
            _ => {}
        }
    }
}

fn header(xml: &mut Xml, bible: &mut Builder) -> Result<(), ReadError> {
    let end = xml.depth() - 1;
    let mut first_work = true;
    while xml.depth() > end {
        match xml.next()? {
            Token::Open(tag) => match tag.name.as_str() {
                "work" if first_work => {
                    bible.abbreviation = tag.get("osisWork").unwrap_or_default().into();
                }
                "title" if first_work => bible.title = xml.line()?,
                "language" if first_work && bible.language.is_empty() => {
                    bible.language = xml.line()?;
                }
                _ => {}
            },
            // Gli altri `<work>` descrivono riferimenti e dizionari.
            Token::Close(name) if name == "work" => first_work = false,
            _ => {}
        }
    }
    Ok(())
}

/// Il riferimento "Gen.1.2", dal primo attributo che lo contiene.
fn reference(tag: &Tag) -> Option<&str> {
    ["osisID", "sID"].iter().find_map(|n| tag.get(n))
}

/// Un pezzo di "Gen.1.2": 1 è il capitolo, 2 il versetto.
fn part(tag: &Tag, index: usize) -> Option<String> {
    let first = reference(tag)?.split_whitespace().next()?;
    // Alcune Bibbie scrivono anche la versione, come in "Bible.ITA:Gen.1.2".
    let first = first.rsplit(':').next()?.split('!').next()?;
    first.split('.').nth(index).map(str::to_owned)
}

/// "Gen.1.2 Gen.1.3" sono due versetti uniti: diventa "2-3".
fn verse_number(tag: &Tag) -> Option<String> {
    let first = part(tag, 2)?;
    let last = reference(tag)?.split_whitespace().last()?.split('!').next()?.rsplit('.').next()?;
    Some(format!("{first}-{last}"))
}
