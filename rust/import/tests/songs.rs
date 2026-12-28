use std::path::{Path, PathBuf};

use presenter_core::{Library, SongDraft, split_slides};
use presenter_import::{
    Choice, Document, Format, Import, ReadError, SongFile, SongImport, SongOutcome, SongResult,
    collect, read_bytes, read_file,
};

fn folder() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../fixtures/import/canti")
}

fn read(name: &str) -> Result<SongFile, ReadError> {
    match read_file(&folder().join(name))? {
        Document::Song(song) => Ok(song),
        Document::Bible(_) => panic!("{name} non è un canto"),
    }
}

fn slides(song: &SongFile) -> Vec<(String, String)> {
    split_slides(&song.draft.text).into_iter().map(|s| (s.label, s.text)).collect()
}

fn pairs(expected: &[(&str, &str)]) -> Vec<(String, String)> {
    expected.iter().map(|(a, b)| (a.to_string(), b.to_string())).collect()
}

#[test]
fn plain_text() {
    let song = read("semplice.txt").unwrap();
    assert_eq!(song.format, Format::Text);
    assert_eq!(song.draft.title, "semplice");
    assert_eq!(
        slides(&song),
        pairs(&[
            ("Slide 1", "Prima riga di prova\nSeconda riga"),
            ("Ritornello", "Perché così è già città"),
            ("Slide 3", "Ultima parte"),
        ])
    );
    let song = read("con intestazione.txt").unwrap();
    assert_eq!(song.draft.title, "Canto con intestazione");
    assert_eq!(song.draft.author, "Autore di prova");
    assert_eq!(slides(&song), pairs(&[("Strofa 1", "Prima riga")]));
}

#[test]
fn accents_in_every_encoding() {
    for name in ["utf8 con bom.txt", "utf16 le.txt", "utf16 be.txt", "windows 1252.txt"] {
        let song = read(name).unwrap();
        assert_eq!(song.draft.title, "Città è già così", "{name}");
        assert_eq!(song.draft.text, "Perché più virtù?\n\nCaffè e tè", "{name}");
    }
}

#[test]
fn openlyrics() {
    let song = read("openlyrics.xml").unwrap();
    assert_eq!(song.format, Format::OpenLyrics);
    assert_eq!(song.draft.title, "Canto OpenLyrics");
    assert_eq!(song.draft.author, "Primo Autore, Secondo Autore");
    let chorus = ("Ritornello", "Testo del ritornello\nsu due gruppi di righe");
    assert_eq!(
        slides(&song),
        pairs(&[
            ("Strofa 1", "Prima riga della strofa\nseconda riga & fine"),
            chorus,
            ("Strofa 2", "Riga della seconda strofa"),
            chorus,
        ])
    );
    assert!(song.notes.is_empty());

    let song = read("openlyrics in due lingue.xml").unwrap();
    assert_eq!(slides(&song), pairs(&[("Strofa 1", "Riga italiana")]));
    assert_eq!(song.notes.len(), 1);
}

#[test]
fn opensong() {
    let song = read("opensong senza estensione").unwrap();
    assert_eq!(song.format, Format::OpenSong);
    assert_eq!(song.draft.title, "Canto OpenSong");
    let chorus = [("Ritornello", "Riga del ritornello"), ("Ritornello", "dopo la divisione")];
    assert_eq!(
        slides(&song),
        pairs(&[
            ("Strofa 1", "Prima strofa\ncontinua la prima"),
            chorus[0],
            chorus[1],
            ("Strofa 2", "Seconda strofa\ncontinua la seconda"),
            chorus[0],
            chorus[1],
            ("Ponte", "Riga del ponte\nsu due righe"),
        ])
    );
}

#[test]
fn chordpro() {
    let song = read("chordpro.cho").unwrap();
    assert_eq!(song.format, Format::ChordPro);
    assert_eq!(song.draft.title, "Canto ChordPro");
    assert_eq!(song.draft.author, "Autore di prova");
    assert_eq!(
        slides(&song),
        pairs(&[
            ("Strofa 1", "Prima riga con accordi\nseconda riga"),
            ("Ritornello", "Riga del ritornello"),
            ("Strofa 2", "Altra strofa"),
            ("Ritornello", "Riga del ritornello"),
        ])
    );
}

#[test]
fn format_comes_from_the_content() {
    let chordpro = std::fs::read(folder().join("chordpro.cho")).unwrap();
    let Document::Song(song) = read_bytes("canto.txt", &chordpro).unwrap() else { panic!() };
    assert_eq!(song.format, Format::ChordPro);
    let openlyrics = std::fs::read(folder().join("openlyrics.xml")).unwrap();
    let Document::Song(song) = read_bytes("canto.txt", &openlyrics).unwrap() else { panic!() };
    assert_eq!(song.format, Format::OpenLyrics);
}

#[test]
fn a_file_name_becomes_a_title() {
    let Document::Song(song) = read_bytes("canto_di_prova.txt", b"testo").unwrap() else {
        panic!()
    };
    assert_eq!(song.draft.title, "canto di prova");
}

#[test]
fn reading_does_not_lock_the_library() {
    let folder = tempfile::tempdir().unwrap();
    let library = Library::open(folder.path().join("libreria.db")).unwrap();
    let mut other = library.reopen().unwrap().unwrap();
    let files = collect(&[self::folder()]).unwrap();
    // Mentre si leggono i file, l'utente salva un'impostazione.
    let mut save = |_| other.set_setting("tema", "chiaro").is_ok();
    assert!(Import::read(&files, &library, &mut save).unwrap().is_some());
}

#[test]
fn wrong_files_say_why() {
    assert!(matches!(read("rovinato.xml"), Err(ReadError::BrokenXml { line: 5 })));
    assert!(matches!(read("binario.doc"), Err(ReadError::UnknownFormat)));
    assert!(matches!(read("dati.json"), Err(ReadError::UnknownFormat)));
    assert!(matches!(read("vuoto.txt"), Err(ReadError::Empty)));
    assert!(matches!(read("non esiste.txt"), Err(ReadError::Io(_))));
    assert_eq!(
        read("rovinato.xml").unwrap_err().to_string(),
        "Il file XML è rovinato, alla riga 5"
    );
}

/// Scrive dei TXT in una cartella nuova e ne prepara l'importazione.
fn plan(library: &Library, files: &[(&str, &str)]) -> SongImport {
    let folder = tempfile::tempdir().unwrap();
    for (name, text) in files {
        std::fs::write(folder.path().join(name), text).unwrap();
    }
    let paths = collect(&[folder.path().to_owned()]).unwrap();
    Import::read(&paths, library, &mut |_| true).unwrap().unwrap().songs
}

fn apply(import: &SongImport, library: &mut Library, choice: Choice) -> SongResult {
    import.apply(library, &|_| choice, &[], &mut |_| true).unwrap().unwrap()
}

fn titles(library: &Library) -> Vec<String> {
    library.search_songs("").unwrap().into_iter().map(|s| s.title).collect()
}

fn library_with(title: &str, text: &str) -> Library {
    let mut library = Library::in_memory().unwrap();
    let draft = SongDraft { title: title.into(), author: "Autore".into(), text: text.into() };
    library.add_song(&draft).unwrap();
    library
}

#[test]
fn a_whole_folder_with_broken_files() {
    let mut library = Library::in_memory().unwrap();
    let files = collect(&[folder()]).unwrap();
    let import = Import::read(&files, &library, &mut |_| true).unwrap().unwrap().songs;
    assert_eq!(import.entries.len(), files.len());
    let result = apply(&import, &mut library, Choice::Skip);
    // Le quattro codifiche dello stesso canto contano una volta sola.
    let expected = SongResult { added: 7, replaced: 0, skipped: 3, failed: 4 };
    assert_eq!(result, expected);
    assert_eq!(library.song_count().unwrap(), 7);

    // Importare di nuovo la stessa cartella non aggiunge nulla.
    let again = Import::read(&files, &library, &mut |_| true).unwrap().unwrap().songs;
    let result = apply(&again, &mut library, Choice::KeepBoth);
    assert_eq!(result, SongResult { added: 0, replaced: 0, skipped: 10, failed: 4 });
}

#[test]
fn duplicates() {
    let files = [("Perche.txt", "nuovo testo"), ("uguale.txt", "Titolo: PERCHÉ\n\nvecchio")];
    let check = |choice, expected: SongResult, texts: &[&str]| {
        let mut library = library_with("Perché", "vecchio");
        let import = plan(&library, &files);
        assert!(matches!(import.entries[0].outcome, SongOutcome::Different(_)));
        assert!(matches!(import.entries[1].outcome, SongOutcome::Same(_)));
        assert_eq!(apply(&import, &mut library, choice), expected);
        let mut found: Vec<String> = library
            .search_songs("")
            .unwrap()
            .iter()
            .map(|s| library.song(s.id).unwrap().text)
            .collect();
        found.sort();
        assert_eq!(found, texts);
    };
    let result = |added, replaced, skipped| SongResult { added, replaced, skipped, failed: 0 };
    check(Choice::Skip, result(0, 0, 2), &["vecchio"]);
    check(Choice::Replace, result(0, 1, 1), &["nuovo testo"]);
    check(Choice::KeepBoth, result(1, 0, 1), &["nuovo testo", "vecchio"]);
}

#[test]
fn duplicates_inside_the_same_import() {
    let files = [("a.txt", "Titolo: Uno\nprimo"), ("b.txt", "Titolo: Uno\nsecondo")];
    let mut library = Library::in_memory().unwrap();
    let import = plan(&library, &files);
    assert!(matches!(import.entries[0].outcome, SongOutcome::New(_)));
    assert!(matches!(import.entries[1].outcome, SongOutcome::Different(_)));
    let result = apply(&import, &mut library, Choice::Replace);
    assert_eq!((result.added, result.replaced), (1, 1));
    let id = library.search_songs("").unwrap()[0].id;
    assert_eq!(library.song(id).unwrap().text, "secondo");
}

#[test]
fn a_choice_for_each_duplicate() {
    let mut library = library_with("Uno", "vecchio");
    let two = SongDraft { title: "Due".into(), text: "vecchio".into(), ..Default::default() };
    library.add_song(&two).unwrap();
    let import = plan(&library, &[("Due.txt", "nuovo"), ("Uno.txt", "nuovo")]);
    let choice = |i| if i == 0 { Choice::KeepBoth } else { Choice::Skip };
    import.apply(&mut library, &choice, &[], &mut |_| true).unwrap().unwrap();
    assert_eq!(titles(&library), ["Due", "Due", "Uno"]);
}

#[test]
fn cancelling_leaves_nothing_behind() {
    let mut library = library_with("Uno", "testo");
    let files = [("a.txt", "a"), ("b.txt", "b"), ("c.txt", "c")];
    let import = plan(&library, &files);
    let stopped = import.apply(&mut library, &|_| Choice::Skip, &[], &mut |done| done < 2).unwrap();
    assert_eq!(stopped, None);
    assert_eq!(titles(&library), ["Uno"]);

    let paths = collect(&[folder()]).unwrap();
    assert!(Import::read(&paths, &library, &mut |done| done < 2).unwrap().is_none());
}

#[test]
fn folders_inside_folders_and_hidden_files() {
    let folder = tempfile::tempdir().unwrap();
    std::fs::create_dir_all(folder.path().join("natale/altri")).unwrap();
    for name in ["b.txt", "A.txt", ".nascosto", "Thumbs.db", "natale/altri/c.txt"] {
        std::fs::write(folder.path().join(name), "testo").unwrap();
    }
    let names: Vec<String> = collect(&[folder.path().to_owned()])
        .unwrap()
        .iter()
        .map(|p| p.file_name().unwrap().to_string_lossy().into_owned())
        .collect();
    assert_eq!(names, ["A.txt", "b.txt", "c.txt"]);
}

#[test]
fn imported_songs_go_into_categories() {
    let folder = tempfile::tempdir().unwrap();
    for (name, text) in [("uno", "Prima riga"), ("due", "Altra riga"), ("tre", "Terza riga")] {
        std::fs::write(folder.path().join(format!("{name}.txt")), text).unwrap();
    }
    let mut library = Library::in_memory().unwrap();
    let files = collect(&[folder.path().to_owned()]).unwrap();
    let read = |library: &Library| Import::read(&files, library, &mut |_| true);
    let songs = |library: &Library, id| library.list_songs("", Some(id)).unwrap().len();

    let first = read(&library).unwrap().unwrap().songs;
    first.apply(&mut library, &|_| Choice::Skip, &["Natale".into()], &mut |_| true).unwrap();
    let night = library.categories().unwrap()[0].id;
    assert_eq!(songs(&library, night), 3);

    // Gli stessi file in altre due: non entra nessun canto, ma ci vanno tutti.
    let again = read(&library).unwrap().unwrap().songs;
    let names = ["natale".to_owned(), "Lode".to_owned()];
    // Se si annulla non restano nemmeno le categorie.
    again.apply(&mut library, &|_| Choice::Skip, &names, &mut |done| done < 2).unwrap();
    assert_eq!(library.categories().unwrap().len(), 1);
    let result = again.apply(&mut library, &|_| Choice::Skip, &names, &mut |_| true);
    assert_eq!(result.unwrap().unwrap().added, 0);
    let categories = library.categories().unwrap();
    assert_eq!(categories.len(), 2);
    assert_eq!(songs(&library, categories[1].id), 3);
    assert_eq!(library.song_count().unwrap(), 3);
}
