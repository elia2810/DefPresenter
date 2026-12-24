//! Riconosce il formato di un file dal contenuto e lo legge.

use std::fmt;
use std::path::Path;

use crate::bible::{self, BibleFile};
use crate::encoding::decode;
use crate::song::{self, SongFile};
use crate::xml::{Token, Xml};

/// Oltre questa misura non è un canto né una Bibbia.
const MAX_BYTES: u64 = 100 * 1024 * 1024;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Format {
    Text,
    OpenLyrics,
    OpenSong,
    ChordPro,
    Zefania,
    Osis,
    OpenSongBible,
    Beblia,
    Usfx,
}

impl fmt::Display for Format {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        f.write_str(match self {
            Self::Text => "TXT",
            Self::OpenLyrics => "OpenLyrics",
            Self::OpenSong | Self::OpenSongBible => "OpenSong",
            Self::ChordPro => "ChordPro",
            Self::Zefania => "Zefania",
            Self::Osis => "OSIS",
            Self::Beblia => "Beblia",
            Self::Usfx => "USFX",
        })
    }
}

/// Perché un file non è entrato. Il testo si mostra così com'è all'utente.
#[derive(Debug, thiserror::Error)]
pub enum ReadError {
    #[error("Non riesco ad aprire il file: {0}")]
    Io(#[from] std::io::Error),
    #[error("Il file è troppo grande")]
    TooLarge,
    #[error("Il file è vuoto")]
    Empty,
    #[error("Formato non riconosciuto")]
    UnknownFormat,
    #[error("Il file XML è rovinato, alla riga {line}")]
    BrokenXml { line: usize },
    #[error("Non contiene testo da proiettare")]
    NoLyrics,
    #[error("Non contiene versetti")]
    NoVerses,
    #[error("È una Bibbia, non un canto")]
    IsBible,
    #[error("È un canto, non una Bibbia")]
    IsSong,
}

#[derive(Debug)]
pub enum Document {
    Song(SongFile),
    Bible(BibleFile),
}

pub fn read_file(path: &Path) -> Result<Document, ReadError> {
    if std::fs::metadata(path)?.len() > MAX_BYTES {
        return Err(ReadError::TooLarge);
    }
    let name = path.file_name().unwrap_or_default().to_string_lossy();
    read_bytes(&name, &std::fs::read(path)?)
}

/// `name` è il nome del file: serve per il titolo, quando dentro non c'è.
pub fn read_bytes(name: &str, bytes: &[u8]) -> Result<Document, ReadError> {
    let text = decode(bytes).ok_or(ReadError::UnknownFormat)?;
    let path = Path::new(name);
    // "canto_di_prova.txt" diventa "canto di prova".
    let stem = path.file_stem().unwrap_or_default().to_string_lossy().replace('_', " ");
    let extension = path.extension().unwrap_or_default().to_string_lossy().to_lowercase();

    if text.trim().is_empty() {
        return Err(ReadError::Empty);
    }
    if text.trim_start().starts_with('<') {
        return Ok(match xml_format(&text)? {
            Format::OpenLyrics => Document::Song(song::openlyrics::read(&text, &stem)?),
            Format::OpenSong => Document::Song(song::opensong::read(&text, &stem)?),
            format => Document::Bible(bible::read(format, &text, name, &stem)?),
        });
    }
    if song::chordpro::matches(&text, &extension) {
        return Ok(Document::Song(song::chordpro::read(&text, &stem)?));
    }
    // Quasi tutto è testo: senza altri indizi ci si fida solo di .txt.
    let plain = matches!(extension.as_str(), "txt" | "text") || !name.contains('.');
    if plain && !text.starts_with("{\\rtf") {
        return Ok(Document::Song(song::txt::read(&text, &stem)?));
    }
    Err(ReadError::UnknownFormat)
}

fn xml_format(text: &str) -> Result<Format, ReadError> {
    let mut xml = Xml::new(text);
    let root = xml.root()?;
    match root.name.as_str() {
        "xmlbible" => return Ok(Format::Zefania),
        "osis" => return Ok(Format::Osis),
        "usfx" => return Ok(Format::Usfx),
        "song" | "bible" => {}
        _ => return Err(ReadError::UnknownFormat),
    }
    // Questi nomi sono usati da due programmi: decide ciò che c'è dentro.
    loop {
        match xml.next()? {
            Token::Open(tag) => match (root.name.as_str(), tag.name.as_str()) {
                ("song", "properties" | "verse" | "lines") => return Ok(Format::OpenLyrics),
                ("bible", "b") => return Ok(Format::OpenSongBible),
                ("bible", "testament" | "book") => return Ok(Format::Beblia),
                ("song", "lyrics") => {
                    return Ok(match next_content(&mut xml)? {
                        Some(tag) if tag == "verse" => Format::OpenLyrics,
                        _ => Format::OpenSong,
                    });
                }
                _ => {}
            },
            Token::End => return Err(ReadError::UnknownFormat),
            _ => {}
        }
    }
}

/// Il nome del primo elemento dentro quello aperto, se viene prima del testo.
fn next_content(xml: &mut Xml) -> Result<Option<String>, ReadError> {
    loop {
        match xml.next()? {
            Token::Open(tag) => return Ok(Some(tag.name)),
            Token::Text(text) if text.trim().is_empty() => {}
            _ => return Ok(None),
        }
    }
}
