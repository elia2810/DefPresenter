use presenter_core::{
    Action, CommandError, Engine, Error, Item, Library, NewBible, NewBook, NewVerse, SongDraft,
};

fn draft(text: &str) -> SongDraft {
    SongDraft { title: "Canto di esempio".into(), author: "Autore".into(), text: text.into() }
}

/// Un motore con un canto di tre slide, già in proiezione dalla prima.
fn showing() -> (Engine, Item) {
    let mut library = Library::in_memory().unwrap();
    let song_id = library.add_song(&draft("[Strofa 1]\nuno\n\ndue\n\ntre")).unwrap();
    let engine = Engine::new(library);
    let item = Item::Song { song_id };
    engine.dispatch(Action::Show { item, index: 0 }, None).unwrap();
    (engine, item)
}

fn index(engine: &Engine) -> usize {
    engine.state().live.as_ref().unwrap().index
}

#[test]
fn nothing_is_live_at_the_start() {
    let engine = Engine::new(Library::in_memory().unwrap());
    let state = engine.state();
    assert!(state.live.is_none() && !state.black);
    for action in [Action::Next, Action::Previous, Action::GoTo(0)] {
        assert!(matches!(engine.dispatch(action, None), Err(CommandError::NothingLive)));
    }
    let missing = Action::Show { item: Item::Song { song_id: 9 }, index: 0 };
    assert!(matches!(engine.dispatch(missing, None), Err(CommandError::Library(Error::NotFound))));
    assert_eq!(engine.state().rev, 0);
}

#[test]
fn from_the_first_slide_to_the_last() {
    let (engine, _) = showing();
    let state = engine.state();
    let live = state.live.as_ref().unwrap();
    assert_eq!((live.title.as_str(), live.subtitle.as_str()), ("Canto di esempio", "Autore"));
    assert_eq!(live.slide().label, "Strofa 1");
    assert_eq!(live.next().unwrap().text, "due");

    assert!(matches!(engine.dispatch(Action::Previous, None), Err(CommandError::AtStart)));
    engine.dispatch(Action::Next, None).unwrap();
    engine.dispatch(Action::Next, None).unwrap();
    assert!(engine.state().live.as_ref().unwrap().next().is_none());
    let before = engine.state();
    assert!(matches!(engine.dispatch(Action::Next, None), Err(CommandError::AtEnd)));
    assert_eq!(engine.state(), before, "un comando rifiutato non cambia nulla");

    engine.dispatch(Action::GoTo(1), None).unwrap();
    assert_eq!(index(&engine), 1);
    assert!(matches!(engine.dispatch(Action::GoTo(3), None), Err(CommandError::NoSuchSlide)));
}

#[test]
fn two_people_pressing_next_move_one_slide() {
    let (engine, _) = showing();
    let seen = engine.state().rev;
    engine.dispatch(Action::Next, Some(seen)).unwrap();
    assert!(matches!(engine.dispatch(Action::Next, Some(seen)), Err(CommandError::Stale)));
    assert!(matches!(engine.dispatch(Action::Previous, Some(seen)), Err(CommandError::Stale)));
    assert_eq!(index(&engine), 1);
    // Gli altri comandi dicono già dove andare, quindi valgono sempre.
    engine.dispatch(Action::GoTo(2), Some(seen)).unwrap();
    engine.dispatch(Action::Black(true), Some(seen)).unwrap();
    assert!(engine.state().black);
}

#[test]
fn two_threads_pressing_next_move_one_slide() {
    for _ in 0..50 {
        let (engine, _) = showing();
        let seen = engine.state().rev;
        let done = std::thread::scope(|s| {
            let press = || engine.dispatch(Action::Next, Some(seen)).is_ok();
            let threads = [s.spawn(press), s.spawn(press), s.spawn(press)];
            threads.into_iter().map(|t| t.join().unwrap() as u32).sum::<u32>()
        });
        assert_eq!((done, index(&engine)), (1, 1));
    }
}

#[test]
fn black_screen() {
    let (engine, item) = showing();
    engine.dispatch(Action::Black(true), None).unwrap();
    let rev = engine.state().rev;
    engine.dispatch(Action::Black(true), None).unwrap();
    assert_eq!(engine.state().rev, rev, "niente è cambiato");
    assert_eq!(index(&engine), 0, "la slide resta al suo posto");

    engine.dispatch(Action::Next, None).unwrap();
    assert!(!engine.state().black, "avanti riaccende lo schermo");

    engine.dispatch(Action::Black(true), None).unwrap();
    engine.dispatch(Action::Show { item, index: 2 }, None).unwrap();
    assert!(!engine.state().black);

    engine.dispatch(Action::Clear, None).unwrap();
    assert!(engine.state().live.is_none());
}

#[test]
fn editing_a_live_song_does_not_change_the_screen() {
    let (engine, item) = showing();
    let Item::Song { song_id } = item else { unreachable!() };
    engine.library().update_song(song_id, &draft("nuovo")).unwrap();
    assert_eq!(engine.state().live.as_ref().unwrap().slides.len(), 3);
    engine.library().delete_song(song_id).unwrap();
    engine.dispatch(Action::Next, None).unwrap();
    assert_eq!(engine.state().live.as_ref().unwrap().slide().text, "due");

    let song_id = engine.library().add_song(&draft("nuovo")).unwrap();
    engine.dispatch(Action::Show { item: Item::Song { song_id }, index: 0 }, None).unwrap();
    assert_eq!(engine.state().live.as_ref().unwrap().slide().text, "nuovo");
}

#[test]
fn an_empty_song_cannot_be_shown() {
    let (engine, item) = showing();
    let song_id = engine.library().add_song(&draft("[Strofa 1]")).unwrap();
    let empty = Action::Show { item: Item::Song { song_id }, index: 0 };
    assert!(matches!(engine.dispatch(empty, None), Err(CommandError::NoSuchSlide)));
    assert_eq!(engine.state().live.as_ref().unwrap().item, Some(item), "resta ciò che c'era");
}

#[test]
fn chapters_carry_their_reference() {
    let mut library = Library::in_memory().unwrap();
    let verse =
        |number, text: &str| NewVerse { chapter: 3, number, last: number, text: text.into() };
    let id = library
        .add_bible(&NewBible {
            name: "Bibbia di prova".into(),
            books: vec![NewBook {
                name: "Giovanni".into(),
                abbreviation: "Gv".into(),
                verses: vec![verse(16, "sedici"), verse(17, "diciassette")],
                ..Default::default()
            }],
            ..Default::default()
        })
        .unwrap();
    let book_id = library.books(id).unwrap()[0].id;
    let engine = Engine::new(library);
    let item = Item::Chapter { book_id, chapter: 3 };
    let state = engine.dispatch(Action::Show { item, index: 1 }, None).unwrap();
    let live = state.live.as_ref().unwrap();
    assert_eq!((live.title.as_str(), live.subtitle.as_str()), ("Giovanni 3", "Bibbia di prova"));
    assert_eq!(live.slide().reference.as_deref(), Some("Giovanni 3:17"));
}

#[test]
fn listeners_receive_every_change_in_order() {
    let (engine, _) = showing();
    let updates = engine.subscribe();
    drop(engine.subscribe());
    engine.dispatch(Action::Next, None).unwrap();
    engine.dispatch(Action::Black(true), None).unwrap();
    engine.dispatch(Action::Black(true), None).unwrap();
    engine.dispatch(Action::Clear, None).unwrap();
    let revs: Vec<u64> = updates.try_iter().map(|s| s.rev).collect();
    assert_eq!(revs, [1, 2, 3, 4]);
}

#[test]
fn a_deleted_song_stays_on_screen_but_loses_its_id() {
    let (engine, item) = showing();
    let Item::Song { song_id } = item else { unreachable!() };
    let updates = engine.subscribe();
    engine.delete_song(song_id).unwrap();

    let state = engine.state();
    let live = state.live.as_ref().unwrap();
    assert_eq!((live.item, live.slide().text.as_str()), (None, "uno"));
    assert_eq!(updates.iter().nth(1).unwrap().rev, state.rev);
    engine.dispatch(Action::Next, Some(state.rev)).unwrap();
    assert_eq!(index(&engine), 1);
    assert!(matches!(engine.delete_song(song_id), Err(Error::NotFound)));

    // SQLite riusa l'id: il canto nuovo non deve sembrare in proiezione.
    assert_eq!(engine.library().add_song(&draft("altro")).unwrap(), song_id);
    assert_eq!(engine.state().live.as_ref().unwrap().item, None);
}

#[test]
fn deleting_something_else_changes_nothing() {
    let (engine, item) = showing();
    let other = engine.library().add_song(&draft("altro")).unwrap();
    let before = engine.state();
    engine.delete_song(other).unwrap();
    assert_eq!(engine.state(), before);
    assert_eq!(before.live.as_ref().unwrap().item, Some(item));
}

#[test]
fn a_deleted_bible_stays_on_screen() {
    let verse = NewVerse { chapter: 1, number: 1, last: 1, text: "Testo".into() };
    let book = NewBook { name: "Libro".into(), verses: vec![verse], ..Default::default() };
    let bible = NewBible { name: "Prova".into(), books: vec![book], ..Default::default() };
    let mut library = Library::in_memory().unwrap();
    let first = library.add_bible(&bible).unwrap();
    let second = library.add_bible(&bible).unwrap();
    let book_id = library.books(first).unwrap()[0].id;
    let engine = Engine::new(library);
    let item = Item::Chapter { book_id, chapter: 1 };
    engine.dispatch(Action::Show { item, index: 0 }, None).unwrap();

    engine.delete_bible(second).unwrap();
    assert_eq!(engine.state().live.as_ref().unwrap().item, Some(item));
    engine.delete_bible(first).unwrap();
    let state = engine.state();
    assert_eq!(state.live.as_ref().unwrap().item, None);
    assert_eq!(state.live.as_ref().unwrap().slide().text, "Testo");
}

#[test]
fn restoring_does_not_interrupt_the_projection() {
    let folder = tempfile::tempdir().unwrap();
    let copy = folder.path().join("copia");
    let (engine, _) = showing();
    Library::in_memory().unwrap().export_to(&copy).unwrap();
    engine.restore_from(&copy).unwrap();
    assert_eq!(engine.library().song_count().unwrap(), 0);
    let state = engine.state();
    assert_eq!(state.live.as_ref().unwrap().item, None);
    engine.dispatch(Action::Next, Some(state.rev)).unwrap();
    assert_eq!(index(&engine), 1);

    assert!(engine.restore_from(&folder.path().join("manca")).is_err());
}

#[test]
fn the_look_travels_with_the_state() {
    let (engine, item) = showing();
    let updates = engine.subscribe();
    let first = updates.recv().unwrap();
    assert!(first.look.idle.is_none() && first.look.themes.is_none());

    engine.set_setting("theme", "light").unwrap();
    assert!(updates.try_recv().is_err(), "il tema della regia non riguarda lo schermo");

    engine.set_setting("idle_screen", r#"{"kind":"stars"}"#).unwrap();
    let state = updates.recv().unwrap();
    assert_eq!(state.look.idle.as_deref(), Some(r#"{"kind":"stars"}"#));
    assert_eq!(state.live, first.live, "ciò che è in proiezione resta");
    assert!(state.rev > first.rev);

    // Lo stesso valore non è un cambio, uno vuoto torna al solito.
    engine.set_setting("idle_screen", r#"{"kind":"stars"}"#).unwrap();
    assert!(updates.try_recv().is_err());
    engine.set_setting("idle_screen", "").unwrap();
    assert!(updates.recv().unwrap().look.idle.is_none());
    engine.dispatch(Action::Show { item, index: 1 }, None).unwrap();
}

#[test]
fn the_look_is_read_at_startup_and_after_a_restore() {
    let folder = tempfile::tempdir().unwrap();
    let copy = folder.path().join("copia.defpresenter");
    let mut library = Library::open(folder.path().join("libreria.db")).unwrap();
    library.set_setting("slide_style_songs", "carta").unwrap();
    library.export_to(&copy).unwrap();
    let engine = Engine::new(library);
    assert_eq!(engine.state().look.songs.as_deref(), Some("carta"));

    engine.set_setting("slide_style_songs", "colline").unwrap();
    engine.restore_from(&copy).unwrap();
    assert_eq!(engine.state().look.songs.as_deref(), Some("carta"));
}

#[test]
fn the_theme_of_a_song_comes_first_then_its_categories() {
    let (engine, item) = showing();
    let Item::Song { song_id } = item else { unreachable!() };
    let theme = |engine: &Engine| engine.state().live.as_ref().unwrap().theme.clone();
    let (first, second) = {
        let mut library = engine.library();
        (library.add_category("Lode").unwrap(), library.add_category("Natale").unwrap())
    };
    let updates = engine.subscribe();
    updates.recv().unwrap();

    // Lo schermo cambia subito, senza riproiettare.
    engine.set_category_theme(second, Some("stelle")).unwrap();
    assert_eq!(theme(&engine), None, "il canto non è ancora lì");
    assert_eq!(engine.state().look.used, ["stelle"]);
    engine.categorize(second, &[song_id], true).unwrap();
    assert_eq!(theme(&engine).as_deref(), Some("stelle"));
    assert!(updates.try_iter().last().unwrap().live.as_ref().unwrap().theme.is_some());

    // Tra due categorie vince quella più in alto nell'elenco.
    engine.categorize(first, &[song_id], true).unwrap();
    assert_eq!(theme(&engine).as_deref(), Some("stelle"), "la prima non ha un tema");
    engine.set_category_theme(first, Some("carta")).unwrap();
    assert_eq!(theme(&engine).as_deref(), Some("carta"));
    engine.set_song_theme(&[song_id], Some("bambini")).unwrap();
    assert_eq!(theme(&engine).as_deref(), Some("bambini"));
    let copy = engine.library().duplicate_song(song_id).unwrap();
    assert_eq!(engine.library().theme_of(copy).unwrap().as_deref(), Some("bambini"));
    assert_eq!(engine.library().theme_uses().unwrap()["bambini"], 2);

    // Tolto il tema si torna indietro di un passo alla volta.
    engine.forget_theme("bambini").unwrap();
    assert_eq!(theme(&engine).as_deref(), Some("carta"));
    engine.delete_category(first).unwrap();
    assert_eq!(theme(&engine).as_deref(), Some("stelle"));
    engine.set_category_theme(second, None).unwrap();
    assert_eq!(theme(&engine), None);
    assert!(engine.state().look.used.is_empty());
    assert!(matches!(engine.set_category_theme(99, None), Err(Error::NotFound)));
    assert!(matches!(engine.library().theme_of(99), Err(Error::NotFound)));

    // L'aspetto fatto apposta arriva subito, e passa anche alle copie.
    let look = |engine: &Engine| engine.state().live.as_ref().unwrap().look.clone();
    engine.set_song_look(song_id, Some("{}")).unwrap();
    assert_eq!(look(&engine).as_deref(), Some("{}"));
    let copy = engine.library().duplicate_song(song_id).unwrap();
    assert_eq!(engine.library().song(copy).unwrap().look.as_deref(), Some("{}"));
    assert_eq!(engine.library().song_looks().unwrap().len(), 2);
    engine.set_song_look(song_id, None).unwrap();
    assert_eq!(look(&engine), None);
    assert!(matches!(engine.set_song_look(99, None), Err(Error::NotFound)));

    // Un canto eliminato resta a schermo com'era.
    engine.set_song_theme(&[song_id], Some("carta")).unwrap();
    engine.delete_song(song_id).unwrap();
    engine.set_setting("slide_style_songs", "colline").unwrap();
    assert_eq!(theme(&engine).as_deref(), Some("carta"));
}
