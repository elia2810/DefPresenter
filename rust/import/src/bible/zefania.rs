//! `<XMLBIBLE>`, `<BIBLEBOOK bnumber>`, `<CHAPTER cnumber>`, `<VERS vnumber>`.

use super::Builder;
use super::canon::RawName;
use crate::ReadError;
use crate::xml::{Token, Xml};

pub fn read(xml: &mut Xml, bible: &mut Builder) -> Result<(), ReadError> {
    let root = xml.root()?;
    bible.title = root.get("biblename").unwrap_or_default().into();
    let mut title = String::new();
    loop {
        match xml.next()? {
            Token::Open(tag) => match tag.name.as_str() {
                "information" => title = information(xml, bible)?,
                "biblebook" => bible.begin_book(RawName {
                    number: tag.get("bnumber").and_then(|n| n.parse().ok()),
                    names: ["bname", "bsname"]
                        .iter()
                        .filter_map(|n| tag.get(n).map(str::to_owned))
                        .collect(),
                    code: None,
                }),
                "chapter" => bible.begin_chapter(tag.get("cnumber")),
                "vers" | "verse" => bible.begin_verse(tag.get("vnumber")),
                "br" => bible.text(" "),
                // Note, titoli, commenti e rimandi.
                "note" | "caption" | "remark" | "xref" | "prolog" | "media" => {
                    xml.skip()?;
                    bible.skipped();
                }
                // `<gr>` e `<style>` contengono testo del versetto.
                _ => {}
            },
            Token::Close(name) if name == "vers" || name == "verse" => bible.end_verse(),
            Token::Text(text) => bible.text(&text),
            Token::End => break,
            _ => {}
        }
    }
    if bible.title.is_empty() {
        bible.title = title;
    }
    Ok(())
}

fn information(xml: &mut Xml, bible: &mut Builder) -> Result<String, ReadError> {
    let end = xml.depth() - 1;
    let mut title = String::new();
    while xml.depth() > end {
        if let Token::Open(tag) = xml.next()? {
            match tag.name.as_str() {
                "title" => title = xml.line()?,
                "language" => bible.language = xml.line()?,
                "identifier" => bible.abbreviation = xml.line()?,
                _ => xml.skip()?,
            }
        }
    }
    Ok(title)
}
