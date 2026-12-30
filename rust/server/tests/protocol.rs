//! Ogni messaggio deve essere identico agli esempi in `fixtures/protocol`, che
//! leggono anche i test in Dart.

use presenter_server::protocol::{
    ActionMessage, BibleMessage, BookMessage, ChapterMessage, ClientMessage, ErrorCode, Hello,
    ItemMessage, LiveMessage, QueryMessage, Role, ServerMessage, SlideMessage, SongDetailsMessage,
    SongMessage, StateMessage,
};
use serde::Serialize;
use serde_json::{Value, json};

const TOKEN: &str = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef";

fn fixture(name: &str) -> String {
    let folder = concat!(env!("CARGO_MANIFEST_DIR"), "/../../fixtures/protocol");
    std::fs::read_to_string(format!("{folder}/{name}.json")).unwrap()
}

fn read(name: &str) -> ClientMessage {
    serde_json::from_str(&fixture(name)).unwrap_or_else(|e| panic!("{name}: {e}"))
}

fn check(name: &str, message: &ServerMessage) {
    let expected: Value = serde_json::from_str(&fixture(name)).unwrap();
    let found: Value = serde_json::from_str(&message.to_json()).unwrap();
    assert_eq!(found, expected, "{name}");
}

fn slide(label: &str, text: &str, reference: Option<&str>) -> SlideMessage {
    SlideMessage { label: label.into(), text: text.into(), reference: reference.map(str::to_owned) }
}

fn song_slides() -> Vec<SlideMessage> {
    vec![
        slide("Strofa 1", "Qui va la prima riga,\npoi la seconda.", None),
        slide("Ritornello", "Una riga con gli accenti: perché, città.", None),
    ]
}

fn verse() -> Vec<SlideMessage> {
    vec![slide("Versetto 1", "Qui comparirà il testo.", Some("Giovanni 3:1"))]
}

#[test]
fn messages_from_clients() {
    let hello = |device_id: &str, name: &str, form: &str, token: Option<&str>| {
        ClientMessage::Hello(Hello {
            v: 1,
            device_id: device_id.into(),
            name: name.into(),
            form: form.into(),
            token: token.map(str::to_owned),
            output: None,
        })
    };
    assert_eq!(read("hello_projector"), hello("proiettore", "Proiettore", "projector", None));
    let ClientMessage::Hello(second) = read("hello_output") else { panic!("non è un hello") };
    assert_eq!(second.output.as_deref(), Some("tv-2"));
    assert_eq!(read("mirroring"), ClientMessage::Mirroring { on: true });
    let phone = hello("telefono-1", "Telefono regia", "phone", Some(TOKEN));
    assert_eq!(read("hello_phone"), phone);
    let claim = ClientMessage::ClaimControl { id: 1, code: "482913".into() };
    assert_eq!(read("claim_control"), claim);

    let song = ItemMessage::Song { song_id: 12 };
    let chapter = ItemMessage::Chapter { book_id: 43, chapter: 3 };
    for (name, id, rev, action) in [
        ("command_next", 2, Some(41), ActionMessage::Next),
        ("command_prev", 3, Some(42), ActionMessage::Prev),
        ("command_show_song", 4, None, ActionMessage::Show { item: song, index: 1 }),
        ("command_show_chapter", 5, None, ActionMessage::Show { item: chapter, index: 0 }),
        ("command_goto", 6, None, ActionMessage::Goto { index: 2 }),
        ("command_black", 7, None, ActionMessage::Black { on: true }),
        ("command_clear", 8, None, ActionMessage::Clear),
    ] {
        assert_eq!(read(name), ClientMessage::Command { id, rev, action }, "{name}");
    }
    for (name, id, query) in [
        ("query_songs", 9, QueryMessage::Songs { text: "esempio".into() }),
        ("query_song", 10, QueryMessage::Song { song_id: 12 }),
        ("query_bibles", 11, QueryMessage::Bibles),
        ("query_books", 12, QueryMessage::Books { bible_id: Some(1) }),
        ("query_chapter", 13, QueryMessage::Chapter { book_id: 43, chapter: 3 }),
    ] {
        assert_eq!(read(name), ClientMessage::Query { id, query }, "{name}");
    }
    let newer = r#"{"type":"qualcosa_di_nuovo","x":1}"#;
    assert_eq!(serde_json::from_str::<ClientMessage>(newer).unwrap(), ClientMessage::Unknown);
}

#[test]
fn messages_to_clients() {
    let song = LiveMessage {
        item: Some(ItemMessage::Song { song_id: 12 }),
        title: "Canto di esempio".into(),
        subtitle: "Autore di esempio".into(),
        slides: song_slides(),
        index: 1,
    };
    let chapter = LiveMessage {
        item: Some(ItemMessage::Chapter { book_id: 43, chapter: 3 }),
        title: "Giovanni 3".into(),
        subtitle: "Bibbia di esempio".into(),
        slides: verse(),
        index: 0,
    };
    let deleted = LiveMessage { item: None, ..song.clone() };
    let state = |rev, black, live| StateMessage {
        rev,
        black,
        live,
        style: None,
        idle: None,
        media: vec![],
    };

    let welcome = ServerMessage::Welcome {
        v: 1,
        server_id: "a1b2c3d4e5f60718".into(),
        name: "PC sala".into(),
        role: Role::Viewer,
        state: state(0, false, None),
    };
    check("welcome", &welcome);
    check("state_song", &ServerMessage::State(state(42, false, Some(song.clone()))));
    check("state_black", &ServerMessage::State(state(43, true, Some(song))));
    let mut styled = state(44, false, Some(chapter));
    styled.style = Some(Box::new(json!({
        "id": "carta", "name": "Carta", "background": "color", "color": "#f6f1e7",
        "dim": 0, "ink": "#1d2a30", "font": "serif",
        "elements": [
            { "id": "parole", "kind": "words", "x": 10, "y": 22, "w": 80, "h": 66,
              "size": 5.4, "font": "serif", "ink": "#1d2a30" },
            { "id": "logo", "kind": "image", "x": 84, "y": 6, "w": 11, "h": 19,
              "image": "slide-3.png" },
        ],
    })));
    styled.idle =
        Some(Box::new(json!({ "free": true, "kind": "stars", "tint": "night", "moving": true })));
    styled.media = vec!["slide-12.mp4".into(), "slide-3.png".into()];
    check("state_chapter", &ServerMessage::State(styled));
    check("state_deleted", &ServerMessage::State(state(45, false, Some(deleted))));
    check("state_empty", &ServerMessage::State(state(46, false, None)));
    let token = Some(TOKEN.to_owned());
    check("role_controller", &ServerMessage::Role { role: Role::Controller, token });
    check("role_viewer", &ServerMessage::Role { role: Role::Viewer, token: None });
    check("result_done", &ServerMessage::result(2, Ok(None)));
    check("result_stale", &ServerMessage::result(2, Err(ErrorCode::Stale)));
    check("result_wrong_code", &ServerMessage::wrong_code(1, ErrorCode::WrongCode, 4));
    check("library_changed", &ServerMessage::LibraryChanged);
    check("error_version", &ServerMessage::refusal(ErrorCode::Version));
    check("error_hello_expected", &ServerMessage::refusal(ErrorCode::HelloExpected));
    check("error_removed", &ServerMessage::refusal(ErrorCode::Removed));
}

#[test]
fn answers_with_data() {
    fn data(value: impl Serialize) -> Result<Option<Value>, ErrorCode> {
        Ok(Some(serde_json::to_value(value).unwrap()))
    }
    let row = |id, title: &str, author: &str| SongMessage {
        id,
        title: title.into(),
        author: author.into(),
    };
    let songs = [row(12, "Canto di esempio", "Autore di esempio"), row(7, "Inno di esempio", "")];
    check("result_songs", &ServerMessage::result(9, data(songs)));
    let song = SongDetailsMessage {
        id: 12,
        title: "Canto di esempio".into(),
        author: "Autore di esempio".into(),
        slides: song_slides(),
    };
    check("result_song", &ServerMessage::result(10, data(song)));
    let bible = BibleMessage {
        id: 1,
        name: "Bibbia di esempio".into(),
        abbreviation: "ESE".into(),
        active: true,
    };
    check("result_bibles", &ServerMessage::result(11, data([bible])));
    let john = BookMessage {
        id: 43,
        code: "JHN".into(),
        name: "Giovanni".into(),
        abbreviation: "Gv".into(),
        group: Some("gospels_and_acts"),
        chapters: vec![1, 2, 3],
    };
    let unknown = BookMessage {
        id: 67,
        code: String::new(),
        name: "Libro sconosciuto".into(),
        abbreviation: "Lib".into(),
        group: None,
        chapters: vec![1],
    };
    check("result_books", &ServerMessage::result(12, data([john, unknown])));
    let chapter =
        ChapterMessage { book_id: 43, chapter: 3, title: "Giovanni 3".into(), slides: verse() };
    check("result_chapter", &ServerMessage::result(13, data(chapter)));
}

#[test]
fn the_theme_depends_on_what_is_live() {
    use presenter_core::{Live, Look, Slide, State};
    let themed = |theme: Option<&str>, reference: Option<&str>, look: Look| {
        let slide = Slide {
            label: "Uno".into(),
            text: "testo".into(),
            reference: reference.map(str::to_owned),
        };
        let live = Live {
            item: None,
            title: String::new(),
            subtitle: String::new(),
            slides: vec![slide].into(),
            index: 0,
            theme: theme.map(str::to_owned),
            look: None,
        };
        StateMessage::from(&State { live: Some(live), look: look.into(), ..Default::default() })
    };
    let state = |reference, look| themed(None, reference, look);
    let look = Look {
        themes: Some(r#"[{"id":"a","size":90},7,{"id":"b"}]"#.into()),
        songs: Some("a".into()),
        bible: Some("b".into()),
        idle: Some(r#"{"kind":"black"}"#.into()),
        used: vec![],
        ..Look::default()
    };
    let song = state(None, look.clone());
    assert_eq!(song.style.unwrap()["size"], 90);
    assert_eq!(song.idle.unwrap()["kind"], "black");
    assert_eq!(state(Some("Libro 1:1"), look.clone()).style.unwrap()["id"], "b");

    // Il tema del canto vince. Se non c'è più vale quello dei canti.
    assert_eq!(themed(Some("b"), None, look.clone()).style.unwrap()["id"], "b");
    assert_eq!(themed(Some("tolto"), None, look.clone()).style.unwrap()["id"], "a");

    // Senza una scelta vale il tema classico, anche se è stato modificato.
    let usual = Look { themes: Some(r#"[{"id":"classico","size":70}]"#.into()), ..Look::default() };
    assert_eq!(state(None, usual).style.unwrap()["size"], 70);

    // I file da scaricare: solo quelli in uso, una volta sola e con nomi semplici.
    let files = Look {
        themes: Some(
            r#"[{"id":"a","background":"video","video":"slide-1.mp4","image":"slide-9.jpg"},
                {"id":"b","background":"image","image":"../segreto.db"},
                {"id":"c","background":"image","image":"slide-3.jpg"}]"#
                .into(),
        ),
        idle: Some(r#"{"kind":"video","video":"slide-1.mp4"}"#.into()),
        ..look.clone()
    };
    assert_eq!(state(None, files.clone()).media, ["slide-1.mp4"]);
    // Anche quelli dei temi di qualche canto, con i loghi.
    let logos = Look {
        themes: files.themes.map(|t| {
            t.replace(
                r#""id":"c","#,
                r#""id":"c","elements":[{"image":"slide-4.png"},7,{"image":"/x"}],"#,
            )
        }),
        used: vec!["c".into(), "tolto".into()],
        ..files
    };
    assert_eq!(state(None, logos).media, ["slide-1.mp4", "slide-3.jpg", "slide-4.png"]);

    // Ciò che non si capisce vale come l'aspetto solito.
    for themes in [None, Some("rovinato"), Some("{}"), Some("[]")] {
        let look = Look { themes: themes.map(str::to_owned), ..look.clone() };
        assert!(state(None, look).style.is_none());
    }
    let look = Look { idle: Some("7".into()), ..look };
    assert!(state(None, look).idle.is_none());
}
