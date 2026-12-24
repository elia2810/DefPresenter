//! Dai byte al testo, qualunque sia la codifica.

use encoding_rs::{Encoding, UTF_8, UTF_16BE, UTF_16LE, WINDOWS_1252};

/// Decodifica un file di testo o XML e uniforma gli a capo. `None` se è un
/// file binario.
///
/// Prima conta il BOM, poi la codifica dichiarata dall'XML. Altrimenti si
/// prova UTF-8, che non si confonde con altro, e infine Windows-1252.
pub fn decode(bytes: &[u8]) -> Option<String> {
    let encoding = if let Some((encoding, _)) = Encoding::for_bom(bytes) {
        encoding
    } else if let Some(encoding) = utf16_without_bom(bytes) {
        encoding
    } else if bytes.contains(&0) {
        return None;
    } else if std::str::from_utf8(bytes).is_ok() {
        // Un XML in UTF-8 che si dichiara in un altro modo è comunque UTF-8.
        UTF_8
    } else {
        declared(bytes).filter(|e| *e != UTF_8).unwrap_or(WINDOWS_1252)
    };
    let (text, _) = encoding.decode_with_bom_removal(bytes);
    let binary = |c: char| c.is_control() && !c.is_whitespace() || c == '\u{fffd}';
    let strange = text.chars().take(4096).filter(|c| binary(*c)).count();
    // Qualche carattere sbagliato capita, molti vogliono dire che non è testo.
    (strange * 20 <= text.chars().take(4096).count())
        .then(|| text.replace("\r\n", "\n").replace('\r', "\n"))
}

/// Un testo occidentale in UTF-16 ha uno zero ogni due byte.
fn utf16_without_bom(bytes: &[u8]) -> Option<&'static Encoding> {
    let sample = &bytes[..bytes.len().min(512) & !1];
    if sample.len() < 4 {
        return None;
    }
    let zeros = |offset: usize| sample.iter().skip(offset).step_by(2).filter(|b| **b == 0).count();
    let (even, odd, half) = (zeros(0), zeros(1), sample.len() / 2);
    match (even * 10 > half * 7, odd * 10 > half * 7) {
        (false, true) if even == 0 => Some(UTF_16LE),
        (true, false) if odd == 0 => Some(UTF_16BE),
        _ => None,
    }
}

/// La codifica scritta in `<?xml … encoding="…"?>`.
fn declared(bytes: &[u8]) -> Option<&'static Encoding> {
    let head = &bytes[..bytes.len().min(200)];
    let head = String::from_utf8_lossy(head);
    let prolog = head.trim_start().strip_prefix("<?xml")?.split("?>").next()?;
    let value = prolog.split("encoding").nth(1)?.trim_start().strip_prefix('=')?.trim_start();
    let name = value.strip_prefix(['"', '\''])?.split(['"', '\'']).next()?;
    Encoding::for_label(name.as_bytes())
}

#[cfg(test)]
mod tests {
    use super::*;

    const TEXT: &str = "Perché così? È già città.\nSeconda riga";

    fn utf16(text: &str, big: bool) -> Vec<u8> {
        text.encode_utf16()
            .flat_map(|u| if big { u.to_be_bytes() } else { u.to_le_bytes() })
            .collect()
    }

    #[test]
    fn accents_survive_every_encoding() {
        let cases = [
            ("utf-8", TEXT.as_bytes().to_vec()),
            ("utf-8 con BOM", ["\u{feff}", TEXT].concat().into_bytes()),
            ("utf-16le con BOM", utf16(&["\u{feff}", TEXT].concat(), false)),
            ("utf-16be con BOM", utf16(&["\u{feff}", TEXT].concat(), true)),
            ("utf-16le", utf16(TEXT, false)),
            ("utf-16be", utf16(TEXT, true)),
            ("windows-1252", WINDOWS_1252.encode(TEXT).0.into_owned()),
        ];
        for (name, bytes) in cases {
            assert_eq!(decode(&bytes).as_deref(), Some(TEXT), "{name}");
        }
    }

    #[test]
    fn xml_declares_its_encoding() {
        // In ISO-8859-2 il byte 0xB3 è "ł", in Windows-1252 è "³".
        let bytes = b"<?xml version='1.0' encoding='ISO-8859-2'?><a>\xb3</a>";
        assert!(decode(bytes).unwrap().contains("<a>ł</a>"));
        let wrong = "<?xml version=\"1.0\" encoding=\"ISO-8859-1\"?><a>è</a>";
        assert!(decode(wrong.as_bytes()).unwrap().contains("<a>è</a>"));
    }

    #[test]
    fn binary_files_are_not_text() {
        assert_eq!(decode(b"\xd0\xcf\x11\xe0\xa1\xb1\x1a\xe1\0\0\0\0\0\0\0\0"), None);
        let noise: Vec<u8> = (0..2000u32).map(|i| (i * 7 % 31 + 1) as u8).collect();
        assert_eq!(decode(&noise), None);
    }

    #[test]
    fn every_newline_becomes_the_same() {
        assert_eq!(decode(b"a\r\nb\rc\nd").as_deref(), Some("a\nb\nc\nd"));
    }

    #[test]
    fn an_empty_file_is_empty_text() {
        assert_eq!(decode(b"").as_deref(), Some(""));
    }
}
