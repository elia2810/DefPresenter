//! `<bible>`, `<testament>`, `<book number>`, `<chapter number>`,
//! `<verse number>`. I libri di solito hanno solo il numero.

use super::Builder;
use super::canon::RawName;
use crate::ReadError;
use crate::xml::{Token, Xml};

pub fn read(xml: &mut Xml, bible: &mut Builder) -> Result<(), ReadError> {
    let root = xml.root()?;
    bible.title = root.get("translation").or(root.get("name")).unwrap_or_default().into();
    bible.language = root.get("language").or(root.get("lang")).unwrap_or_default().into();
    loop {
        match xml.next()? {
            Token::Open(tag) => match tag.name.as_str() {
                "book" => bible.begin_book(RawName {
                    number: tag.get("number").and_then(|n| n.parse().ok()),
                    names: tag.get("name").map(str::to_owned).into_iter().collect(),
                    code: None,
                }),
                "chapter" => bible.begin_chapter(tag.get("number")),
                "verse" => bible.begin_verse(tag.get("number")),
                _ => {}
            },
            Token::Close(name) if name == "verse" => bible.end_verse(),
            Token::Text(text) => bible.text(&text),
            Token::End => return Ok(()),
            _ => {}
        }
    }
}
