//! `<usfx>`, `<book id>`, `<c id>`, `<v id>`.
//!
//! Il versetto può racchiudere il testo, oppure cominciare con `<v/>` e finire
//! con `<ve/>`, il versetto dopo o il capitolo dopo.

use super::Builder;
use super::canon::RawName;
use crate::ReadError;
use crate::xml::{Token, Xml};

/// Introduzioni, glossari e altre pagine che non sono libri della Bibbia.
const EXTRAS: [&str; 13] =
    ["FRT", "INT", "BAK", "CNC", "GLO", "TDX", "NDX", "OTH", "XXA", "XXB", "XXC", "XXD", "XXE"];

pub fn read(xml: &mut Xml, bible: &mut Builder) -> Result<(), ReadError> {
    xml.root()?;
    loop {
        match xml.next()? {
            Token::Open(tag) => match tag.name.as_str() {
                "languagecode" => bible.language = xml.line()?,
                "book" => {
                    let code = tag.get("id").map(str::to_owned);
                    if code.as_deref().is_some_and(|c| EXTRAS.contains(&c)) {
                        xml.skip()?;
                        continue;
                    }
                    bible.begin_book(RawName { code, ..Default::default() });
                }
                "h" => {
                    let name = xml.line()?;
                    bible.name_book(name);
                }
                "c" => bible.begin_chapter(tag.get("id")),
                "v" => bible.begin_verse(tag.get("id")),
                "ve" => bible.end_verse(),
                // Note, rimandi, titoli e tutto ciò che sta attorno al testo.
                "f" | "x" | "s" | "d" | "id" | "ide" | "toc" | "rem" | "fig" | "cl" | "cp"
                | "ca" | "va" | "vp" | "ef" | "r" | "rq" | "fe" => {
                    xml.skip()?;
                    bible.skipped();
                }
                // Paragrafi usati come titolo, per esempio `<p sfm="mt">`.
                "p" if tag.get("sfm").is_some_and(is_heading) => {
                    xml.skip()?;
                    bible.skipped();
                }
                "p" | "q" | "b" | "optionallinebreak" => bible.text(" "),
                _ => {}
            },
            // `<v id="1"/>` si apre e chiude subito, ma il testo viene dopo.
            // Quando invece racchiude il testo, finisce qui.
            Token::Close(name) if name == "v" && bible.has_text() => bible.end_verse(),
            Token::Close(name) if name == "book" => bible.end_verse(),
            Token::Text(text) => bible.text(&text),
            Token::End => return Ok(()),
            _ => {}
        }
    }
}

fn is_heading(marker: &str) -> bool {
    let marker = marker.trim_end_matches(|c: char| c.is_ascii_digit());
    matches!(
        marker,
        "mt" | "mte" | "ms" | "mr" | "s" | "sr" | "r" | "d" | "sp" | "h" | "cl" | "rem"
    )
}
