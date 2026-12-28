//! Riempie una libreria con canti e Bibbie finti, per provare l'app mentre si
//! sviluppa. È un esempio, quindi non finisce mai nella versione distribuita.
//!
//! ```text
//! cargo run -p presenter_import --example libreria_di_prova -- prova.db
//! ```

use std::error::Error;
use std::path::Path;

use presenter_core::{Book, CANON, Library, NewBible, NewBook, NewVerse, SongDraft};

const LINES: [&str; 6] = [
    "Qui va la prima riga della strofa,",
    "poi una seconda riga un poco più lunga,",
    "una terza riga breve,",
    "e la quarta chiude il pensiero.",
    "Una quinta riga, se serve,",
    "e infine l'ultima riga.",
];

/// Titolo, autore, e per ogni slide etichetta, righe e riga da cui partire.
type Song = (&'static str, &'static str, &'static [(&'static str, usize, usize)]);

const SONGS: [Song; 12] = [
    (
        "Canto di esempio",
        "Autore di esempio",
        &[("Strofa 1", 6, 0), ("Strofa 2", 6, 1), ("Strofa 3", 6, 2)],
    ),
    (
        "Canto di apertura",
        "Tradizionale",
        &[
            ("Strofa 1", 3, 0),
            ("Ritornello", 3, 2),
            ("Strofa 2", 3, 3),
            ("Ritornello", 3, 2),
            ("Strofa 3", 3, 1),
        ],
    ),
    (
        "Canto della sera",
        "Autore di esempio",
        &[("Strofa 1", 4, 0), ("Strofa 2", 4, 1), ("Strofa 3", 4, 2)],
    ),
    ("Canto di Natale", "Tradizionale", &[("Strofa 1", 4, 0), ("Strofa 2", 4, 2)]),
    (
        "Canto di lode",
        "Secondo autore",
        &[("Strofa 1", 4, 0), ("Ritornello", 2, 3), ("Strofa 2", 4, 1)],
    ),
    (
        "Canto con etichette libere",
        "Terzo autore",
        &[("Lode", 3, 0), ("Sole", 3, 1), ("Luna", 4, 2), ("Acqua", 3, 3)],
    ),
    (
        "Inno di esempio",
        "Secondo autore",
        &[("Strofa 1", 4, 0), ("Strofa 2", 4, 1), ("Strofa 3", 4, 3)],
    ),
    ("Canto del mattino", "Quarto autore", &[("Strofa 1", 4, 0), ("Strofa 2", 4, 2)]),
    (
        "Canto con un titolo lungo per provare lo spazio",
        "Autore di esempio, trad. Secondo autore",
        &[("Strofa 1", 5, 0), ("Strofa 2", 5, 1)],
    ),
    ("Perché così è già città", "", &[("", 4, 0), ("", 4, 1), ("Finale", 2, 2)]),
    ("Canto breve", "Quarto autore", &[("Strofa 1", 2, 0)]),
    (
        "Canto molto lungo",
        "Tradizionale",
        &[
            ("Strofa 1", 6, 0),
            ("Strofa 2", 6, 1),
            ("Strofa 3", 6, 2),
            ("Strofa 4", 6, 3),
            ("Strofa 5", 6, 4),
            ("Strofa 6", 6, 5),
            ("Strofa 7", 12, 0),
        ],
    ),
];

const CATEGORIES: [(&str, &[&str]); 3] = [
    ("Lode", &["Canto di lode", "Canto di apertura", "Canto di esempio"]),
    ("Adorazione", &["Canto della sera", "Canto di esempio"]),
    ("Natale", &["Canto di Natale"]),
];

/// Quanti capitoli ha ognuno dei 66 libri.
const CHAPTERS: [u32; 66] = [
    50, 40, 27, 36, 34, 24, 21, 4, 31, 24, 22, 25, 29, 36, 10, 13, 10, 42, 150, 31, 12, 8, 66, 52,
    5, 48, 12, 14, 3, 9, 1, 4, 7, 3, 3, 3, 2, 14, 4, 28, 16, 24, 21, 28, 16, 16, 13, 6, 6, 4, 4, 5,
    3, 6, 4, 3, 1, 13, 5, 5, 3, 5, 1, 1, 1, 22,
];

fn main() -> Result<(), Box<dyn Error>> {
    let path = std::env::args().nth(1).ok_or("Uso: libreria_di_prova <file>")?;
    if Path::new(&path).exists() {
        return Err(format!("{path} esiste già: scegli un altro nome o cancellalo").into());
    }
    let mut library = Library::open(&path)?;
    for (title, author, slides) in SONGS {
        let text: Vec<String> = slides
            .iter()
            .map(|(label, count, from)| {
                let lines: Vec<&str> = (0..*count).map(|i| LINES[(from + i) % 6]).collect();
                let header = if label.is_empty() { String::new() } else { format!("[{label}]\n") };
                header + &lines.join("\n")
            })
            .collect();
        library.add_song(&SongDraft {
            title: title.into(),
            author: author.into(),
            text: text.join("\n\n"),
        })?;
    }
    for (name, titles) in CATEGORIES {
        let category = library.add_category(name)?;
        for title in titles {
            library.categorize(category, &[library.songs_titled(title)?[0].id], true)?;
        }
    }
    let mut setlist = Vec::new();
    for title in ["Canto di apertura", "Canto di lode", "Canto della sera"] {
        setlist.push(library.songs_titled(title)?[0].id);
    }
    library.set_setlist(&setlist)?;
    library.add_bible(&bible("Bibbia di esempio", "ESE", &CANON[..66]))?;
    library.add_bible(&bible("Nuovo Testamento di prova", "NTP", &CANON[39..66]))?;
    println!("{path}: {} canti e {} Bibbie finte", library.song_count()?, library.bibles()?.len());
    Ok(())
}

fn bible(name: &str, abbreviation: &str, books: &[Book]) -> NewBible {
    let books = books.iter().map(|book| {
        let verses = (1..=CHAPTERS[book.position()]).flat_map(|chapter| {
            // Lunghezze diverse, come in una Bibbia vera.
            let count = 6 + (book.position() as u32 * 7 + chapter * 5) % 34;
            (1..=count).map(move |number| {
                let mut text = format!("Qui comparirà il testo di {} {chapter}:{number}.", book.name);
                if number % 5 == 0 {
                    text += " Questo versetto è più lungo degli altri, così si vede come va a capo quando le parole non entrano tutte su una riga sola.";
                }
                NewVerse { chapter, number, last: number, text }
            })
        });
        NewBook {
            code: book.code.into(),
            name: book.name.into(),
            abbreviation: book.abbreviation.into(),
            group: Some(book.group),
            verses: verses.collect(),
        }
    });
    NewBible {
        name: name.into(),
        abbreviation: abbreviation.into(),
        language: "it".into(),
        source_file: String::new(),
        books: books.collect(),
    }
}
