//! Lettura XML a flusso, ridotta a ciò che serve ai lettori.
//!
//! Non apre mai entità o file esterni.

use quick_xml::Reader;
use quick_xml::events::{BytesRef, BytesStart, Event};

use crate::ReadError;

#[derive(Debug)]
pub enum Token {
    Open(Tag),
    /// Nome minuscolo e senza prefisso.
    Close(String),
    Text(String),
    End,
}

#[derive(Debug)]
pub struct Tag {
    /// Minuscolo e senza prefisso.
    pub name: String,
    attributes: Vec<(String, String)>,
}

impl Tag {
    /// Il valore di un attributo, senza badare a maiuscole e prefissi.
    pub fn get(&self, name: &str) -> Option<&str> {
        self.attributes
            .iter()
            .find(|(n, _)| n.eq_ignore_ascii_case(name))
            .map(|(_, v)| v.trim())
            .filter(|v| !v.is_empty())
    }
}

pub struct Xml<'a> {
    source: &'a str,
    reader: Reader<&'a [u8]>,
    depth: usize,
}

impl<'a> Xml<'a> {
    pub fn new(source: &'a str) -> Self {
        let mut reader = Reader::from_str(source);
        // `<v id="1"/>` diventa apertura e chiusura: un caso in meno.
        reader.config_mut().expand_empty_elements = true;
        Self { source, reader, depth: 0 }
    }

    /// Quanti elementi sono aperti.
    pub fn depth(&self) -> usize {
        self.depth
    }

    pub fn next(&mut self) -> Result<Token, ReadError> {
        loop {
            let event = match self.reader.read_event() {
                Ok(event) => event,
                Err(_) => return Err(self.broken()),
            };
            return Ok(match event {
                Event::Start(tag) => {
                    self.depth += 1;
                    Token::Open(self.tag(&tag)?)
                }
                Event::End(tag) => {
                    self.depth -= 1;
                    Token::Close(local(tag.local_name().as_ref()))
                }
                Event::Text(text) => Token::Text(text.into_inner().into_owned()),
                Event::CData(data) => Token::Text(data.into_inner().into_owned()),
                Event::GeneralRef(entity) => Token::Text(resolve(&entity)),
                // Un file interrotto a metà finisce con elementi ancora aperti.
                Event::Eof if self.depth > 0 => return Err(self.broken()),
                Event::Eof => Token::End,
                _ => continue,
            });
        }
    }

    /// Il primo elemento del file.
    pub fn root(&mut self) -> Result<Tag, ReadError> {
        loop {
            match self.next()? {
                Token::Open(tag) => return Ok(tag),
                Token::End => return Err(ReadError::UnknownFormat),
                Token::Text(text) if !text.trim().is_empty() => {
                    return Err(ReadError::UnknownFormat);
                }
                _ => {}
            }
        }
    }

    /// Salta l'elemento appena aperto, con tutto ciò che contiene.
    pub fn skip(&mut self) -> Result<(), ReadError> {
        let end = self.depth - 1;
        while self.depth > end {
            self.next()?;
        }
        Ok(())
    }

    /// Il testo dell'elemento appena aperto, compreso quello annidato.
    pub fn text(&mut self) -> Result<String, ReadError> {
        let end = self.depth - 1;
        let mut out = String::new();
        while self.depth > end {
            if let Token::Text(text) = self.next()? {
                out.push_str(&text);
            }
        }
        Ok(out)
    }

    /// Come [`text`](Self::text), su una riga sola.
    pub fn line(&mut self) -> Result<String, ReadError> {
        Ok(self.text()?.split_whitespace().collect::<Vec<_>>().join(" "))
    }

    fn tag(&self, start: &BytesStart) -> Result<Tag, ReadError> {
        let mut attributes = Vec::new();
        for attribute in start.attributes() {
            let attribute = attribute.map_err(|_| self.broken())?;
            let name = local(attribute.key.local_name().as_ref());
            attributes.push((name, unescape(&attribute.value)));
        }
        Ok(Tag { name: local(start.local_name().as_ref()), attributes })
    }

    fn broken(&self) -> ReadError {
        let position = (self.reader.buffer_position() as usize).min(self.source.len());
        let line = self.source.as_bytes()[..position].iter().filter(|b| **b == b'\n').count() + 1;
        ReadError::BrokenXml { line }
    }
}

fn local(name: &str) -> String {
    name.to_lowercase()
}

fn resolve(entity: &BytesRef) -> String {
    if let Ok(Some(c)) = entity.resolve_char_ref() {
        return c.to_string();
    }
    let name: &str = entity;
    named(name).map_or_else(|| format!("&{name};"), str::to_owned)
}

/// Le entità di XML e quelle di HTML che capitano nei testi italiani.
fn named(name: &str) -> Option<&'static str> {
    Some(match name {
        "amp" => "&",
        "lt" => "<",
        "gt" => ">",
        "quot" => "\"",
        "apos" => "'",
        "nbsp" => " ",
        "agrave" => "à",
        "egrave" => "è",
        "eacute" => "é",
        "igrave" => "ì",
        "ograve" => "ò",
        "ugrave" => "ù",
        "Agrave" => "À",
        "Egrave" => "È",
        "laquo" => "«",
        "raquo" => "»",
        "lsquo" => "‘",
        "rsquo" => "’",
        "ldquo" => "“",
        "rdquo" => "”",
        "ndash" => "–",
        "mdash" => "—",
        "hellip" => "…",
        _ => return None,
    })
}

fn unescape(value: &str) -> String {
    let mut out = String::with_capacity(value.len());
    let mut rest = value;
    while let Some(start) = rest.find('&') {
        out.push_str(&rest[..start]);
        rest = &rest[start..];
        let Some(end) = rest.find(';') else { break };
        let name = &rest[1..end];
        let code = name.strip_prefix('#').and_then(|n| match n.strip_prefix(['x', 'X']) {
            Some(hex) => u32::from_str_radix(hex, 16).ok(),
            None => n.parse().ok(),
        });
        match (code.and_then(char::from_u32), named(name)) {
            (Some(c), _) => out.push(c),
            (_, Some(text)) => out.push_str(text),
            _ => out.push_str(&rest[..=end]),
        }
        rest = &rest[end + 1..];
    }
    out + rest
}

#[cfg(test)]
mod tests {
    use super::*;

    fn all_text(source: &str) -> Result<String, ReadError> {
        let mut xml = Xml::new(source);
        xml.root()?;
        let text = xml.text()?;
        while !matches!(xml.next()?, Token::End) {}
        Ok(text)
    }

    #[test]
    fn entities_and_cdata() {
        let source = "<a>uno &amp; due &#232; &#xE9; &agrave; <![CDATA[<b>]]> &strana;</a>";
        assert_eq!(all_text(source).unwrap(), "uno & due è é à <b> &strana;");
    }

    #[test]
    fn external_entities_are_never_read() {
        let source = "<!DOCTYPE a [<!ENTITY f SYSTEM \"file:///C:/Windows/win.ini\">]><a>&f;</a>";
        assert_eq!(all_text(source).unwrap(), "&f;");
    }

    #[test]
    fn broken_files_say_where() {
        for (source, expected) in [("<a>\n<b>\n</a>", 3), ("<a>\n\n<b>uno", 3), ("<a\nx=1>", 2)] {
            match all_text(source) {
                Err(ReadError::BrokenXml { line }) => assert_eq!(line, expected, "{source:?}"),
                other => panic!("{source:?}: {other:?}"),
            }
        }
    }

    #[test]
    fn names_ignore_case_and_prefix() {
        let mut xml = Xml::new("<x:Song Titolo=\"L&apos;uno &#38; due\"/>");
        let tag = xml.root().unwrap();
        assert_eq!(tag.name, "song");
        assert_eq!(tag.get("TITOLO"), Some("L'uno & due"));
        assert_eq!(tag.get("altro"), None);
    }
}
