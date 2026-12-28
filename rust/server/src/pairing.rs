//! Codice, token e QR: come un telefono arriva a questo PC e si fa dare il
//! permesso.

use std::collections::HashMap;
use std::net::Ipv4Addr;
use std::time::{Duration, Instant};

use qrcode::{Color, EcLevel, QrCode};
use sha2::{Digest, Sha256};

/// Numeri imprevedibili presi dal sistema.
fn random<const N: usize>() -> [u8; N] {
    let mut bytes = [0; N];
    getrandom::fill(&mut bytes).expect("il sistema dà sempre numeri casuali");
    bytes
}

fn hex(bytes: &[u8]) -> String {
    bytes.iter().map(|b| format!("{b:02x}")).collect()
}

/// Sei cifre, tutte ugualmente probabili.
pub fn new_code() -> String {
    const CODES: u32 = 1_000_000;
    loop {
        let number = u32::from_le_bytes(random());
        // Oltre l'ultimo multiplo alcune cifre uscirebbero più spesso.
        if number < u32::MAX - u32::MAX % CODES {
            return format!("{:06}", number % CODES);
        }
    }
}

pub fn new_token() -> String {
    hex(&random::<32>())
}

pub fn new_server_id() -> String {
    hex(&random::<8>())
}

/// Ciò che si salva al posto del token. Il token è lungo e casuale: basta
/// un'impronta semplice.
pub fn fingerprint(token: &str) -> String {
    hex(&Sha256::digest(token.as_bytes()))
}

/// Confronta senza far capire, dal tempo impiegato, quante cifre sono giuste.
pub fn same(a: &str, b: &str) -> bool {
    a.len() == b.len() && a.bytes().zip(b.bytes()).fold(0, |d, (x, y)| d | (x ^ y)) == 0
}

/// Quanti codici sbagliati ha scritto ognuno nell'ultimo minuto.
#[derive(Default)]
pub struct Attempts(HashMap<String, Vec<Instant>>);

impl Attempts {
    pub const MOST: usize = 5;
    pub const WINDOW: Duration = Duration::from_secs(60);

    /// Quanti tentativi restano a chi ha tutti questi nomi.
    pub fn left(&mut self, names: &[String], now: Instant) -> usize {
        self.0.retain(|_, times| {
            times.retain(|t| now.duration_since(*t) < Self::WINDOW);
            !times.is_empty()
        });
        let used = names.iter().filter_map(|n| self.0.get(n)).map(Vec::len).max();
        Self::MOST.saturating_sub(used.unwrap_or(0))
    }

    pub fn wrong(&mut self, names: &[String], now: Instant) {
        for name in names {
            self.0.entry(name.clone()).or_default().push(now);
        }
    }
}

/// L'indirizzo da mettere nel QR. Il codice non c'è mai: così il QR si può
/// mostrare a tutta l'assemblea.
pub fn link(address: Ipv4Addr, port: u16, server_id: &str) -> String {
    format!("defpresenter://pair?h={address}&p={port}&id={server_id}")
}

/// Un QR da disegnare: una riga dopo l'altra, `true` dove è scuro.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct Qr {
    pub side: usize,
    pub dark: Vec<bool>,
}

impl Qr {
    /// `None` se il testo è troppo lungo.
    pub fn new(text: &str) -> Option<Self> {
        let code = QrCode::with_error_correction_level(text, EcLevel::M).ok()?;
        let dark = code.to_colors().into_iter().map(|c| c == Color::Dark).collect();
        Some(Self { side: code.width(), dark })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn codes_and_tokens() {
        let codes: Vec<String> = (0..50).map(|_| new_code()).collect();
        assert!(codes.iter().all(|c| c.len() == 6 && c.bytes().all(|b| b.is_ascii_digit())));
        assert_ne!(codes[0], codes[1]);
        assert_eq!(new_token().len(), 64);
        assert_ne!(new_token(), new_token());
        assert_eq!(
            fingerprint("abc"),
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        );
        assert!(same("482913", "482913"));
        assert!(!same("482913", "482914") && !same("482913", "48291") && !same("", "0"));
    }

    #[test]
    fn five_wrong_codes_a_minute() {
        let mut attempts = Attempts::default();
        let start = Instant::now();
        let (phone, address) = ("telefono".to_owned(), "192.168.1.9".to_owned());
        for i in 0..5 {
            assert_eq!(attempts.left(&[phone.clone(), address.clone()], start), 5 - i);
            // Ogni volta un telefono diverso, ma dallo stesso indirizzo.
            attempts.wrong(&[format!("{phone} {i}"), address.clone()], start);
        }
        assert_eq!(attempts.left(&[phone.clone(), address.clone()], start), 0);
        assert_eq!(attempts.left(&[phone.clone(), "altro".into()], start), 5);
        let later = start + Attempts::WINDOW;
        assert_eq!(attempts.left(&[phone, address], later), 5);
        assert!(attempts.0.is_empty(), "non si accumulano");
    }

    #[test]
    fn the_qr_holds_the_link() {
        let link = link(Ipv4Addr::new(192, 168, 1, 20), 47470, "a1b2c3d4e5f60718");
        assert_eq!(link, "defpresenter://pair?h=192.168.1.20&p=47470&id=a1b2c3d4e5f60718");
        let qr = Qr::new(&link).unwrap();
        assert_eq!(qr.dark.len(), qr.side * qr.side);
        // I tre quadrati negli angoli.
        let last = qr.side - 1;
        assert!(qr.dark[0] && qr.dark[last] && qr.dark[last * qr.side]);
    }
}
