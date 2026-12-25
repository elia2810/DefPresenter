use std::path::{Path, PathBuf};

use presenter_core::{Action, BookGroup, Engine, Item, Library};
use presenter_import::{
    BibleFile, BibleImport, BibleProblem, Document, Format, Import, ReadError, SongOutcome,
    read_file,
};

fn path(name: &str) -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../fixtures/import/bibbie").join(name)
}

fn read(name: &str) -> Result<BibleFile, ReadError> {
    match read_file(&path(name))? {
        Document::Bible(file) => Ok(file),
        Document::Song(_) => panic!("{name} non è una Bibbia"),
    }
}

fn import(name: &str) -> BibleImport {
    BibleImport { path: path(name), file: read(name).unwrap() }
}

#[test]
fn every_format_gives_the_same_bible() {
    let files = [
        ("zefania.xml", Format::Zefania),
        ("osis che racchiude.xml", Format::Osis),
        ("osis con inizio e fine.xml", Format::Osis),
        ("opensong.xml", Format::OpenSongBible),
        ("beblia.xml", Format::Beblia),
        ("usfx con inizio e fine.xml", Format::Usfx),
        ("usfx che racchiude.xml", Format::Usfx),
    ];
    for (name, format) in files {
        let file = read(name).unwrap_or_else(|e| panic!("{name}: {e}"));
        assert_eq!(file.format, format, "{name}");
        let books: Vec<(&str, &str, &str)> = file
            .bible
            .books
            .iter()
            .map(|b| (b.code.as_str(), b.name.as_str(), b.abbreviation.as_str()))
            .collect();
        assert_eq!(books, [("GEN", "Genesi", "Gen"), ("JHN", "Giovanni", "Gv")], "{name}");
        assert_eq!(file.bible.books[1].group, Some(BookGroup::GospelsAndActs));
        let verses: Vec<(u32, u32, &str)> = file
            .bible
            .books
            .iter()
            .flat_map(|b| &b.verses)
            .map(|v| (v.chapter, v.number, v.text.as_str()))
            .collect();
        assert_eq!(
            verses,
            [
                (1, 1, "Primo testo di prova."),
                (1, 2, "Secondo testo, con una virgola."),
                (1, 3, "Terzo testo: è già così."),
                (2, 1, "Altro capitolo."),
                (3, 16, "Testo del Vangelo di prova."),
            ],
            "{name}"
        );
        assert_eq!((file.book_count(), file.chapter_count(), file.verse_count()), (2, 3, 5));
    }
}

#[test]
fn name_and_language() {
    let file = read("zefania.xml").unwrap();
    let bible = &file.bible;
    assert_eq!((bible.name.as_str(), bible.abbreviation.as_str()), ("Bibbia di prova", "PROVA"));
    assert_eq!((bible.language.as_str(), bible.source_file.as_str()), ("it", "zefania.xml"));

    // USFX non ha un nome: vale quello del file.
    let file = read("usfx che racchiude.xml").unwrap();
    assert_eq!(file.bible.name, "usfx che racchiude");
    assert_eq!(file.bible.abbreviation, "UCR");
    assert_eq!(read("opensong.xml").unwrap().bible.abbreviation, "BDP");
}

#[test]
fn accents_in_windows_1252() {
    let file = read("windows 1252.xml").unwrap();
    assert_eq!(file.bible.name, "Città");
    assert_eq!(file.bible.books[0].verses[0].text, "Perché così è già città.");
}

#[test]
fn unusual_canons_and_verses() {
    let file = read("difficile.xml").unwrap();
    let names: Vec<&str> = file.bible.books.iter().map(|b| b.name.as_str()).collect();
    // Il libro sconosciuto va in fondo, quello senza versetti non c'è.
    assert_eq!(names, ["Tobia", "Giovanni", "Libro inventato"]);
    assert_eq!(file.bible.books[0].code, "TOB");
    assert_eq!((file.bible.books[2].code.as_str(), file.bible.books[2].group), ("", None));

    let verses: Vec<(u32, u32, u32, &str)> = file.bible.books[1]
        .verses
        .iter()
        .map(|v| (v.chapter, v.number, v.last, v.text.as_str()))
        .collect();
    assert_eq!(
        verses,
        [
            (1, 1, 1, "Uno."),
            (1, 2, 3, "Due e tre."),
            (1, 4, 4, ""),
            (1, 7, 7, "Sette continua."),
            (3, 1, 1, "Capitolo tre."),
        ]
    );
    let text = |items: &[&str]| items.iter().map(|s| s.to_string()).collect::<Vec<_>>();
    assert_eq!(
        file.problems,
        [
            BibleProblem::UnknownBooks(text(&["Libro inventato"])),
            BibleProblem::EmptyVerses(text(&["Giovanni 1:4"])),
            BibleProblem::MissingVerses(text(&["Giovanni 1:5", "Giovanni 1:6", "Giovanni 2"])),
            BibleProblem::UnnumberedVerses(1),
        ]
    );
    assert_eq!(
        file.problems[2].to_string(),
        "3 versetti mancanti: Giovanni 1:5, Giovanni 1:6, Giovanni 2"
    );
}

#[test]
fn split_verses_marked_only_at_the_start_and_end() {
    let file = read("usfx con versetti divisi.xml").unwrap();
    let verses: Vec<(u32, u32, u32, &str)> = file.bible.books[0]
        .verses
        .iter()
        .map(|v| (v.chapter, v.number, v.last, v.text.as_str()))
        .collect();
    assert_eq!(
        verses,
        [
            (1, 1, 1, "Uno."),
            (1, 2, 2, "Prima metà e seconda metà."),
            (1, 3, 4, "Tre e quattro senza fine"),
            (2, 1, 1, "Altro capitolo."),
        ]
    );
    assert!(file.problems.is_empty());
}

#[test]
fn wrong_files_say_why() {
    assert!(matches!(read("rovinata.xml"), Err(ReadError::BrokenXml { line: 5 })));
    assert!(matches!(read("senza versetti.xml"), Err(ReadError::NoVerses)));
}

#[test]
fn songs_and_bibles_together() {
    let library = Library::in_memory().unwrap();
    let names =
        ["zefania.xml", "../canti/openlyrics.xml", "rovinata.xml", "osis che racchiude.xml"];
    let files = names.map(path);
    let import = Import::read(&files, &library, &mut |_| true).unwrap().unwrap();
    let bibles: Vec<Format> = import.bibles.iter().map(|b| b.file.format).collect();
    assert_eq!(bibles, [Format::Zefania, Format::Osis]);
    let songs = &import.songs.entries;
    assert_eq!((songs[0].path.as_path(), songs.len()), (files[1].as_path(), 2));
    assert!(matches!(songs[0].outcome, SongOutcome::New(_)));
    assert!(matches!(songs[1].outcome, SongOutcome::Failed(ReadError::BrokenXml { .. })));
}

#[test]
fn from_the_file_to_the_screen() {
    let mut library = Library::in_memory().unwrap();
    let import = import("beblia.xml");
    let id = import.apply(&mut library, &mut |_| true).unwrap().unwrap();
    let john = &library.search_books(id, "gv").unwrap()[0];
    assert_eq!(john.chapters, [3]);
    let item = Item::Chapter { book_id: john.id, chapter: 3 };

    let engine = Engine::new(library);
    let state = engine.dispatch(Action::Show { item, index: 0 }, None).unwrap();
    let slide = state.live.as_ref().unwrap().slide();
    assert_eq!(slide.text, "Testo del Vangelo di prova.");
    assert_eq!(slide.reference.as_deref(), Some("Giovanni 3:16"));
}

#[test]
fn cancelling_leaves_nothing_behind() {
    let mut library = Library::in_memory().unwrap();
    let import = import("beblia.xml");
    assert_eq!(import.apply(&mut library, &mut |books| books < 1).unwrap(), None);
    assert!(library.bibles().unwrap().is_empty());
}
