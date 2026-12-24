//! Un canto per file. `Titolo:` e `Autore:` in cima sono facoltativi.

use presenter_core::fold;

use super::SongFile;
use crate::{Format, ReadError};

pub fn read(text: &str, stem: &str) -> Result<SongFile, ReadError> {
    let (mut title, mut author) = (None, None);
    let mut rest = text;
    // Le intestazioni finiscono alla prima riga di testo vero.
    while !rest.is_empty() {
        let (line, after) = rest.split_once('\n').unwrap_or((rest, ""));
        if !line.trim().is_empty() {
            let Some((key, value)) = line.split_once(':') else { break };
            let slot = match fold(key).as_str() {
                "titolo" | "title" => &mut title,
                "autore" | "artista" | "author" | "artist" => &mut author,
                _ => break,
            };
            if slot.is_some() {
                break;
            }
            *slot = Some(value.trim());
        }
        rest = after;
    }
    SongFile::new(Format::Text, title.unwrap_or(""), author.unwrap_or(""), rest, stem)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn song(text: &str) -> (String, String, String) {
        let d = read(text, "nome del file").unwrap().draft;
        (d.title, d.author, d.text)
    }

    #[test]
    fn title_from_the_header_or_the_file_name() {
        assert_eq!(
            song("Titolo: Uno\nAutore: Due\n\ntesto\n"),
            ("Uno".into(), "Due".into(), "testo".into())
        );
        assert_eq!(song("AUTHOR: Due\nTitle: Uno\ntesto").0, "Uno");
        assert_eq!(
            song("testo\nTitolo: no"),
            ("nome del file".into(), "".into(), "testo\nTitolo: no".into())
        );
        assert_eq!(song("Titolo:\n\ntesto").0, "nome del file");
    }

    #[test]
    fn other_lines_with_a_colon_are_lyrics() {
        assert_eq!(song("Disse: vieni\nqui").2, "Disse: vieni\nqui");
    }

    #[test]
    fn without_lyrics_it_is_an_error() {
        assert!(matches!(read("Titolo: Uno\n", "x"), Err(ReadError::NoLyrics)));
        assert!(matches!(read("[Strofa 1]\n\n", "x"), Err(ReadError::NoLyrics)));
    }
}
