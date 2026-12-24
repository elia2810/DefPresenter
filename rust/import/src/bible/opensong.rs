//! `<bible>`, `<b n>`, `<c n>`, `<v n>`. I libri hanno solo il nome.

use super::Builder;
use super::canon::RawName;
use crate::ReadError;
use crate::xml::{Token, Xml};

pub fn read(xml: &mut Xml, bible: &mut Builder) -> Result<(), ReadError> {
    let root = xml.root()?;
    bible.title = root.get("name").or(root.get("n")).unwrap_or_default().into();
    loop {
        match xml.next()? {
            Token::Open(tag) => match tag.name.as_str() {
                "b" => bible.begin_book(RawName {
                    names: tag.get("n").map(str::to_owned).into_iter().collect(),
                    ..Default::default()
                }),
                "c" => bible.begin_chapter(tag.get("n")),
                // Con `t` il versetto continua fino a quel numero.
                "v" => match (tag.get("n"), tag.get("t")) {
                    (Some(first), Some(last)) => {
                        bible.begin_verse(Some(&format!("{first}-{last}")))
                    }
                    (first, _) => bible.begin_verse(first),
                },
                "title" if !bible.in_verse() => {
                    let title = xml.line()?;
                    if bible.title.is_empty() {
                        bible.title = title;
                    }
                }
                _ => {}
            },
            Token::Close(name) if name == "v" => bible.end_verse(),
            Token::Text(text) => bible.text(&text),
            Token::End => return Ok(()),
            _ => {}
        }
    }
}
