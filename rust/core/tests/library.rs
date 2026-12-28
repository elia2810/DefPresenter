use presenter_core::{Device, Error, Library, NewBible, NewBook, NewVerse, SongDraft};
use tempfile::tempdir;

fn song(title: &str, author: &str, text: &str) -> SongDraft {
    SongDraft { title: title.into(), author: author.into(), text: text.into() }
}

fn titles(library: &Library, query: &str) -> Vec<String> {
    library.search_songs(query).unwrap().into_iter().map(|s| s.title).collect()
}

fn bible(name: &str) -> NewBible {
    let verse =
        |chapter, number, last, text: &str| NewVerse { chapter, number, last, text: text.into() };
    let book = |code: &str, name: &str, abbreviation: &str, verses| NewBook {
        code: code.into(),
        name: name.into(),
        abbreviation: abbreviation.into(),
        group: presenter_core::Book::by_code(code).map(|b| b.group),
        verses,
    };
    NewBible {
        name: name.into(),
        books: vec![
            book(
                "JHN",
                "Giovanni",
                "Gv",
                vec![
                    verse(1, 1, 1, "Testo uno"),
                    verse(1, 2, 3, "Testo unito"),
                    verse(1, 4, 4, ""),
                    verse(2, 1, 1, "Altro capitolo"),
                ],
            ),
            book("1JN", "1 Giovanni", "1Gv", vec![verse(1, 1, 1, "Testo")]),
        ],
        ..Default::default()
    }
}

#[test]
fn a_new_library_is_empty() {
    let folder = tempdir().unwrap();
    let library = Library::open(folder.path().join("dati/libreria.db")).unwrap();
    assert_eq!(library.song_count().unwrap(), 0);
    assert!(library.search_songs("").unwrap().is_empty());
    assert!(library.search_songs("stelle").unwrap().is_empty());
    assert!(library.bibles().unwrap().is_empty());
    assert!(library.active_bible().unwrap().is_none());
    assert!(library.books(1).unwrap().is_empty());
    assert!(matches!(library.song(1), Err(Error::NotFound)));
    assert!(matches!(library.chapter(1, 1), Err(Error::NotFound)));
    assert_eq!(library.setting("tema").unwrap(), None);
}

#[test]
fn a_damaged_library_is_left_alone() {
    let folder = tempdir().unwrap();
    let path = folder.path().join("libreria.db");
    let text = "questo non è un database ".repeat(100);
    std::fs::write(&path, &text).unwrap();
    assert!(matches!(Library::open(&path), Err(Error::Damaged)));
    assert_eq!(std::fs::read_to_string(&path).unwrap(), text);
}

#[test]
fn everything_survives_a_restart() {
    let folder = tempdir().unwrap();
    let path = folder.path().join("libreria.db");
    let id = {
        let mut library = Library::open(&path).unwrap();
        library.set_setting("tema", "scuro").unwrap();
        library.set_setting("tema", "chiaro").unwrap();
        library.add_song(&song("Canto", "", "uno\n\ndue")).unwrap()
    };
    let library = Library::open(&path).unwrap();
    assert_eq!(library.song(id).unwrap().slides().len(), 2);
    assert_eq!(library.setting("tema").unwrap().as_deref(), Some("chiaro"));
    assert_eq!(library.settings().unwrap(), [("tema".into(), "chiaro".into())].into());
}

#[test]
fn songs_are_cleaned_edited_and_deleted() {
    let mut library = Library::in_memory().unwrap();
    let id =
        library.add_song(&song("  Un   canto ", " Autore ", "\r\nuno\r\n\r\ndue\r\n")).unwrap();
    let saved = library.song(id).unwrap();
    assert_eq!((saved.title.as_str(), saved.author.as_str()), ("Un canto", "Autore"));
    assert_eq!(saved.text, "uno\n\ndue");
    assert!(saved.created_at > 0);

    library.update_song(id, &song("Nuovo titolo", "", "tre")).unwrap();
    assert_eq!(titles(&library, "nuovo"), ["Nuovo titolo"]);
    assert!(titles(&library, "due").is_empty(), "l'indice contiene ancora il testo vecchio");

    library.delete_song(id).unwrap();
    assert!(titles(&library, "nuovo").is_empty());
    assert!(matches!(library.delete_song(id), Err(Error::NotFound)));
    assert!(matches!(library.update_song(id, &song("x", "", "")), Err(Error::NotFound)));
    assert!(matches!(library.add_song(&song("  ", "", "testo")), Err(Error::EmptyTitle)));
}

#[test]
fn a_duplicate_gets_its_own_title() {
    let mut library = Library::in_memory().unwrap();
    let id = library.add_song(&song("Uno", "Autore", "[A]\ntesto")).unwrap();
    let copy = library.duplicate_song(id).unwrap();
    library.duplicate_song(id).unwrap();
    library.duplicate_song(id).unwrap();
    assert_eq!(titles(&library, ""), ["Uno", "Uno (copia 2)", "Uno (copia 3)", "Uno (copia)"]);
    let copy = library.song(copy).unwrap();
    assert_eq!((copy.author.as_str(), copy.text.as_str()), ("Autore", "[A]\ntesto"));
    assert!(matches!(library.duplicate_song(99), Err(Error::NotFound)));
}

#[test]
fn search_ignores_accents_and_case() {
    let mut library = Library::in_memory().unwrap();
    library.add_song(&song("Perché così", "Niccolò", "Città e virtù")).unwrap();
    library.add_song(&song("Altro", "", "niente")).unwrap();
    for query in ["perche", "PERCHÉ", "cosi perche", "citta", "Virtu\u{300}", "niccolo", "per"] {
        assert_eq!(titles(&library, query), ["Perché così"], "{query}");
    }
    assert!(titles(&library, "perche niente").is_empty());
}

#[test]
fn search_accepts_anything_the_user_types() {
    let mut library = Library::in_memory().unwrap();
    library.add_song(&song("L'amore AND la pace", "", "a \"virgolette\" (b)")).unwrap();
    for query in ["l'am", "l’amore", "AND", "\"virgolette\"", "(b", "amore-la", "pace*"] {
        let found = titles(&library, query);
        let expected = if query == "amore-la" { 0 } else { 1 };
        assert_eq!(found.len(), expected, "{query}");
    }
    for query in ["\"", "*", "()", "title:x", "NEAR(", "-"] {
        library.search_songs(query).unwrap();
    }
}

#[test]
fn titles_come_first_and_lists_are_alphabetical() {
    let mut library = Library::in_memory().unwrap();
    library.add_song(&song("Zeta", "", "stelle stelle stelle")).unwrap();
    library.add_song(&song("Sotto le stelle", "", "altro")).unwrap();
    library.add_song(&song("Èlogio", "", "x")).unwrap();
    library.add_song(&song("edera", "", "x")).unwrap();
    assert_eq!(titles(&library, "stelle"), ["Sotto le stelle", "Zeta"]);
    assert_eq!(titles(&library, " "), ["edera", "Èlogio", "Sotto le stelle", "Zeta"]);
}

#[test]
fn the_closest_title_comes_first() {
    let mut library = Library::in_memory().unwrap();
    // Il titolo identico ha il testo più lungo: per la sola ricerca nel testo
    // finirebbe in fondo.
    let long = "parole qualsiasi del testo ".repeat(60);
    for (title, text) in [
        ("936. Il tuo canto della sera", "canto sera canto sera"),
        ("941. Quanto è bello il canto della sera", "canto sera"),
        ("526. CANTO SERA", long.as_str()),
        ("107. Canto serale in due parti", "canto sera"),
        ("310. Un altro canto sera", "canto sera"),
        ("280. Titolo diverso", "canto sera canto sera canto sera"),
        ("12. Niente", "niente"),
    ] {
        library.add_song(&song(title, "", text)).unwrap();
    }
    let expected = [
        "526. CANTO SERA",
        "107. Canto serale in due parti",
        "310. Un altro canto sera",
        "936. Il tuo canto della sera",
        "941. Quanto è bello il canto della sera",
        "280. Titolo diverso",
    ];
    for query in ["canto sera", "Canto  Sèra", "canto, sera"] {
        assert_eq!(titles(&library, query), expected, "{query}");
    }
    // Anche con le parole in un altro ordine il titolo batte il testo.
    assert_eq!(titles(&library, "sera canto").last().unwrap(), "280. Titolo diverso");
}

#[test]
fn songs_can_be_found_by_number() {
    let mut library = Library::in_memory().unwrap();
    library.add_song(&song("5260. Uno", "", "526 526 526")).unwrap();
    library.add_song(&song("Due", "", "526 526 526")).unwrap();
    library.add_song(&song("526. Tre", "", "x")).unwrap();
    assert_eq!(titles(&library, "526"), ["526. Tre", "5260. Uno", "Due"]);
    assert_eq!(titles(&library, "526 tre"), ["526. Tre"]);
    // Un titolo fatto solo di un numero resta un titolo.
    library.add_song(&song("7", "", "x")).unwrap();
    assert_eq!(titles(&library, "7"), ["7"]);
}

#[test]
fn bibles_books_and_chapters() {
    let mut library = Library::in_memory().unwrap();
    let first = library.add_bible(&bible("Prima")).unwrap();
    let second = library.add_bible(&bible("Seconda")).unwrap();

    let books = library.books(first).unwrap();
    assert_eq!(books[0].chapters, [1, 2]);
    assert_eq!(books[0].group, Some(presenter_core::BookGroup::GospelsAndActs));

    let names = |query: &str| -> Vec<String> {
        library.search_books(first, query).unwrap().into_iter().map(|b| b.name).collect()
    };
    assert_eq!(names("giov"), ["Giovanni", "1 Giovanni"]);
    assert_eq!(names("1gv"), ["1 Giovanni"]);
    assert_eq!(names("GV"), ["Giovanni"]);
    assert_eq!(names("1giov"), ["1 Giovanni"]);
    assert_eq!(names("").len(), 2);
    assert!(names("salmi").is_empty());

    let chapter = library.chapter(books[0].id, 1).unwrap();
    assert_eq!(chapter.title(), "Giovanni 1");
    let slides = chapter.slides();
    assert_eq!(slides.len(), 2, "il versetto vuoto non si proietta");
    assert_eq!(slides[0].label, "Versetto 1");
    assert_eq!(slides[0].reference.as_deref(), Some("Giovanni 1:1"));
    assert_eq!(slides[1].label, "Versetti 2-3");
    assert_eq!(slides[1].reference.as_deref(), Some("Giovanni 1:2-3"));

    assert_eq!(library.active_bible().unwrap().unwrap().id, first);
    library.set_active_bible(second).unwrap();
    assert_eq!(library.active_bible().unwrap().unwrap().id, second);
    library.delete_bible(second).unwrap();
    assert_eq!(library.active_bible().unwrap().unwrap().id, first);
    assert!(library.books(second).unwrap().is_empty());
    assert!(matches!(library.set_active_bible(second), Err(Error::NotFound)));
}

#[test]
fn a_dropped_transaction_changes_nothing() {
    let mut library = Library::in_memory().unwrap();
    {
        let transaction = library.transaction().unwrap();
        transaction.add_song(&song("Canto", "", "uno")).unwrap();
        // Importazione annullata a metà: niente commit.
        let stopped = transaction.add_bible(&bible("Prova"), &mut |books| books < 1).unwrap();
        assert_eq!(stopped, None);
    }
    assert_eq!(library.song_count().unwrap(), 0);
    assert!(library.bibles().unwrap().is_empty());
}

#[test]
fn reading_works_while_another_connection_writes() {
    let folder = tempdir().unwrap();
    let mut library = Library::open(folder.path().join("libreria.db")).unwrap();
    library.add_song(&song("Canto", "", "uno")).unwrap();
    let mut background = library.reopen().unwrap().unwrap();
    let transaction = background.transaction().unwrap();
    transaction.add_song(&song("Nuovo", "", "due")).unwrap();

    assert_eq!(titles(&library, ""), ["Canto"]);
    transaction.commit().unwrap();
    assert_eq!(titles(&library, ""), ["Canto", "Nuovo"]);
}

#[test]
fn every_change_leaves_a_mark() {
    let folder = tempdir().unwrap();
    let mut library = Library::open(folder.path().join("libreria.db")).unwrap();
    let start = library.change_mark().unwrap();
    titles(&library, "");
    assert_eq!(library.change_mark().unwrap(), start, "leggere non è cambiare");
    let id = library.add_song(&song("Uno", "", "x")).unwrap();
    let added = library.change_mark().unwrap();
    assert_ne!(added, start);
    // Un'importazione usa un collegamento suo.
    let mut other = library.reopen().unwrap().unwrap();
    other.delete_song(id).unwrap();
    assert_ne!(library.change_mark().unwrap(), added);
}

#[test]
fn backup_and_restore() {
    let folder = tempdir().unwrap();
    let copy = folder.path().join("copia.defpresenter");
    let mut library = Library::open(folder.path().join("a/libreria.db")).unwrap();
    library.add_song(&song("Perché", "", "uno")).unwrap();
    library.add_bible(&bible("Prova")).unwrap();
    library.set_setting("tema", "chiaro").unwrap();
    library.export_to(&copy).unwrap();
    library.export_to(&copy).unwrap();

    let mut other = Library::open(folder.path().join("b/libreria.db")).unwrap();
    other.add_song(&song("Da sostituire", "", "x")).unwrap();
    other.restore_from(&copy).unwrap();

    assert_eq!(titles(&other, ""), ["Perché"]);
    assert_eq!(titles(&other, "perche"), ["Perché"]);
    assert!(titles(&other, "sostituire").is_empty());
    assert_eq!(other.setting("tema").unwrap().as_deref(), Some("chiaro"));
    let id = other.bibles().unwrap()[0].id;
    assert_eq!(other.books(id).unwrap().len(), 2);
    // Dopo il ripristino si continua a lavorare normalmente.
    other.add_song(&song("Nuovo", "", "y")).unwrap();
    // Nessun file provvisorio rimasto.
    let left: Vec<_> = std::fs::read_dir(folder.path().join("b"))
        .unwrap()
        .map(|f| f.unwrap().file_name().into_string().unwrap())
        .filter(|n| n.contains(".tmp"))
        .collect();
    assert!(left.is_empty(), "{left:?}");
}

#[test]
fn phones_belong_to_this_pc() {
    let folder = tempdir().unwrap();
    let copy = folder.path().join("copia.defpresenter");
    let phone = |id: &str, name: &str| Device {
        id: id.into(),
        name: name.into(),
        kind: "phone".into(),
        token_hash: format!("impronta di {name}"),
    };
    let mut library = Library::open(folder.path().join("a/libreria.db")).unwrap();
    assert_eq!(library.server_id(|| "primo".into()).unwrap(), "primo");
    assert_eq!(library.server_id(|| "altro".into()).unwrap(), "primo");
    library.authorize_device(&phone("1", "Regia")).unwrap();
    library.authorize_device(&phone("2", "palco")).unwrap();
    // Di nuovo: vale solo l'ultimo token.
    library.authorize_device(&phone("1", "Zona regia")).unwrap();
    assert_eq!(library.devices().unwrap(), [phone("2", "palco"), phone("1", "Zona regia")]);
    library.device_seen("2", "Tablet").unwrap();
    assert_eq!(library.devices().unwrap()[0].name, "Tablet");
    assert!(matches!(library.device_seen("9", "x"), Err(Error::NotFound)));
    library.export_to(&copy).unwrap();

    // Su un altro PC telefoni e id restano i suoi.
    let mut other = Library::open(folder.path().join("b/libreria.db")).unwrap();
    other.server_id(|| "secondo".into()).unwrap();
    other.authorize_device(&phone("3", "Suo")).unwrap();
    other.restore_from(&copy).unwrap();
    assert_eq!(other.server_id(|| "altro".into()).unwrap(), "secondo");
    assert_eq!(other.devices().unwrap(), [phone("3", "Suo")]);

    library.forget_device("1").unwrap();
    library.forget_device("1").unwrap();
    assert_eq!(library.devices().unwrap().len(), 1);
}

#[test]
fn restoring_a_wrong_file_changes_nothing() {
    let folder = tempdir().unwrap();
    let mut library = Library::open(folder.path().join("libreria.db")).unwrap();
    library.add_song(&song("Canto", "", "uno")).unwrap();

    let text = folder.path().join("lettera.txt");
    std::fs::write(&text, "non sono un database, ma sono abbastanza lungo ".repeat(40)).unwrap();
    assert!(matches!(library.restore_from(&text), Err(Error::NotALibrary(_))));

    let empty = folder.path().join("vuoto.db");
    std::fs::write(&empty, "").unwrap();
    assert!(matches!(library.restore_from(&empty), Err(Error::NotALibrary(_))));

    assert!(library.restore_from(&folder.path().join("manca")).is_err());
    assert_eq!(titles(&library, ""), ["Canto"]);
}

#[test]
fn search_is_fast_with_five_thousand_songs() {
    // Parole inventate, prese a rotazione con un generatore fisso.
    const SYLLABLES: [&str; 12] =
        ["lu", "ce", "ma", "ré", "so", "le", "ca", "nto", "vi", "tà", "gra", "zie"];
    let mut seed = 7u64;
    let mut next = |n: usize| {
        seed = seed.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
        (seed >> 33) as usize % n
    };
    let mut word = || (0..2 + next(2)).map(|_| SYLLABLES[next(12)]).collect::<String>();

    let folder = tempdir().unwrap();
    let mut library = Library::open(folder.path().join("libreria.db")).unwrap();
    let transaction = library.transaction().unwrap();
    for i in 0..5000 {
        let line = |word: &mut dyn FnMut() -> String| (0..6).map(|_| word()).collect::<Vec<_>>();
        let text: Vec<String> = (0..16)
            .map(|l| line(&mut word).join(" ") + if l % 4 == 3 { "\n" } else { "" })
            .collect();
        let title = format!("{} {} {i}", word(), word());
        transaction.add_song(&song(&title, "Autore", &text.join("\n"))).unwrap();
    }
    transaction.commit().unwrap();

    for query in ["", "l", "lu", "luce", "canto vita", "grazie luce sole", "zzz", "4321"] {
        let start = std::time::Instant::now();
        let found = library.search_songs(query).unwrap().len();
        let elapsed = start.elapsed();
        println!("{query:20} {found:5} canti in {elapsed:?}");
        assert!(elapsed.as_millis() < 50, "«{query}» ha impiegato {elapsed:?}");
    }
}

fn names(library: &Library) -> Vec<(String, u32)> {
    library.categories().unwrap().into_iter().map(|c| (c.name, c.song_count)).collect()
}

fn listed(library: &Library, query: &str, category: Option<i64>) -> Vec<String> {
    let songs = library.list_songs(query, category).unwrap();
    songs.into_iter().map(|s| s.song.title).collect()
}

#[test]
fn a_song_can_be_in_many_categories() {
    let mut library = Library::in_memory().unwrap();
    let [one, two, three] =
        ["Uno", "Due", "Tre"].map(|t| library.add_song(&song(t, "", "parole")).unwrap());
    let praise = library.add_category("  Lode  e adorazione ").unwrap();
    let night = library.add_category("Natale").unwrap();
    assert_eq!(library.add_category("NATÀLE").unwrap(), night, "stesso nome, stessa categoria");
    assert!(matches!(library.add_category("  "), Err(Error::EmptyName)));

    library.categorize(praise, &[one, two, one, 99], true).unwrap();
    library.categorize(night, &[two], true).unwrap();
    library.categorize(99, &[two], true).unwrap();
    assert_eq!(names(&library), [("Lode e adorazione".into(), 2), ("Natale".into(), 1)]);
    assert_eq!(library.categories_of(two).unwrap(), [praise, night]);
    assert_eq!(listed(&library, "", Some(praise)), ["Due", "Uno"]);
    assert_eq!(listed(&library, "parole", Some(night)), ["Due"]);
    assert_eq!(listed(&library, "", None).len(), 3);
    let all = library.list_songs("due", None).unwrap();
    assert_eq!(all[0].categories, [praise, night]);

    // La copia sta dove stava l'originale.
    let copy = library.duplicate_song(two).unwrap();
    assert_eq!(library.categories_of(copy).unwrap(), [praise, night]);
    library.delete_song(copy).unwrap();

    library.categorize(praise, &[one, three], false).unwrap();
    assert_eq!(listed(&library, "", Some(praise)), ["Due"]);
    library.delete_category(praise).unwrap();
    assert_eq!(library.song_count().unwrap(), 3, "i canti restano");
    assert_eq!(library.categories_of(two).unwrap(), [night]);
    assert!(matches!(library.delete_category(praise), Err(Error::NotFound)));
}

#[test]
fn categories_have_different_names_and_colors() {
    let mut library = Library::in_memory().unwrap();
    let ids: Vec<i64> =
        (0..9).map(|i| library.add_category(&format!("Categoria {i}")).unwrap()).collect();
    let colors: Vec<u32> = library.categories().unwrap().iter().map(|c| c.color).collect();
    assert_eq!(colors, [0, 1, 2, 3, 4, 5, 6, 7, 0]);
    // Il colore lasciato libero torna in uso.
    library.delete_category(ids[3]).unwrap();
    library.add_category("Nuova").unwrap();
    assert_eq!(library.categories().unwrap().last().unwrap().color, 3);

    library.rename_category(ids[0], "categoria 0").unwrap();
    assert!(matches!(
        library.rename_category(ids[0], "CATEGORIA 1"),
        Err(Error::CategoryExists(name)) if name == "CATEGORIA 1"
    ));
    assert!(matches!(library.rename_category(ids[3], "Altra"), Err(Error::NotFound)));
    assert_eq!(names(&library)[0].0, "categoria 0");
}

#[test]
fn the_setlist_keeps_its_order() {
    let mut library = Library::in_memory().unwrap();
    let ids = ["Uno", "Due", "Tre"].map(|t| library.add_song(&song(t, "", "x")).unwrap());
    let titles = |library: &Library| -> Vec<String> {
        library.setlist().unwrap().into_iter().map(|s| s.title).collect()
    };
    library.set_setlist(&[ids[2], ids[0], ids[2], 99, ids[1]]).unwrap();
    assert_eq!(titles(&library), ["Tre", "Uno", "Due"]);
    library.set_setlist(&[ids[1], ids[2], ids[0]]).unwrap();
    assert_eq!(titles(&library), ["Due", "Tre", "Uno"]);
    library.delete_song(ids[2]).unwrap();
    assert_eq!(titles(&library), ["Due", "Uno"]);
    library.set_setlist(&[]).unwrap();
    assert!(titles(&library).is_empty());
}

#[test]
fn categories_and_setlist_are_in_the_backup() {
    let folder = tempdir().unwrap();
    let copy = folder.path().join("copia.defpresenter");
    let mut library = Library::open(folder.path().join("a/libreria.db")).unwrap();
    let ids = ["Uno", "Due"].map(|t| library.add_song(&song(t, "", "x")).unwrap());
    let night = library.add_category("Natale").unwrap();
    library.categorize(night, &[ids[1]], true).unwrap();
    library.set_setlist(&[ids[1], ids[0]]).unwrap();
    library.export_to(&copy).unwrap();

    let mut other = Library::open(folder.path().join("b/libreria.db")).unwrap();
    let old = other.add_song(&song("Vecchio", "", "x")).unwrap();
    let gone = other.add_category("Da sostituire").unwrap();
    other.categorize(gone, &[old], true).unwrap();
    other.set_setlist(&[old]).unwrap();
    other.restore_from(&copy).unwrap();
    assert_eq!(names(&other), [("Natale".into(), 1)]);
    assert_eq!(listed(&other, "", Some(night)), ["Due"]);
    assert_eq!(other.setlist().unwrap()[0].title, "Due");
}
