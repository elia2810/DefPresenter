//! Qualunque cosa ci sia nel file, il lettore risponde: con un risultato o con
//! un errore, mai andando in crash.

use std::path::Path;

use presenter_import::{collect, read_bytes};

/// Numeri a caso, ma sempre gli stessi.
struct Random(u64);

impl Random {
    fn below(&mut self, n: usize) -> usize {
        self.0 = self.0.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
        (self.0 >> 33) as usize % n
    }
}

fn samples() -> Vec<(String, Vec<u8>)> {
    let folder = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../fixtures/import");
    let files = collect(&[folder]).unwrap();
    assert!(files.len() > 20);
    files
        .iter()
        .map(|p| (p.file_name().unwrap().to_string_lossy().into_owned(), std::fs::read(p).unwrap()))
        .collect()
}

#[test]
fn files_cut_at_any_point() {
    for (name, bytes) in samples() {
        for end in 0..bytes.len() {
            let _ = read_bytes(&name, &bytes[..end]);
        }
    }
}

#[test]
fn files_damaged_at_random() {
    const PIECES: [&[u8]; 12] =
        [b"<", b">", b"/>", b"\"", b"&", b"[", b"]", b"\n\n", b"\0", b" , ", b"\xc3", b"{c: "];
    let mut random = Random(42);
    for (name, bytes) in samples().iter().filter(|(_, b)| !b.is_empty()) {
        for _ in 0..400 {
            let mut damaged = bytes.clone();
            for _ in 0..1 + random.below(4) {
                let at = random.below(damaged.len());
                match random.below(4) {
                    0 => damaged[at] = random.below(256) as u8,
                    1 => {
                        let end = (at + random.below(30)).min(damaged.len());
                        damaged.drain(at..end);
                    }
                    2 => {
                        let piece = PIECES[random.below(PIECES.len())];
                        damaged.splice(at..at, piece.iter().copied());
                    }
                    // Ripete un pezzo del file in un altro punto.
                    _ => {
                        let from = random.below(damaged.len());
                        let to = (from + random.below(60)).min(damaged.len());
                        let copy = damaged[from..to].to_vec();
                        damaged.splice(at..at, copy);
                    }
                }
                if damaged.is_empty() {
                    break;
                }
            }
            let _ = read_bytes(name, &damaged);
        }
    }
}
