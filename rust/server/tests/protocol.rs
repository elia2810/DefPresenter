//! Ogni messaggio deve essere identico agli esempi in `fixtures/protocol`, che
//! leggono anche i test in Dart.

use presenter_server::protocol::{
    ClientMessage, ErrorCode, Kind, LiveMessage, Role, ServerMessage, SlideMessage, StateMessage,
};
use serde_json::Value;

fn fixture(name: &str) -> String {
    let folder = concat!(env!("CARGO_MANIFEST_DIR"), "/../../fixtures/protocol");
    std::fs::read_to_string(format!("{folder}/{name}.json")).unwrap()
}

fn check(name: &str, message: &ServerMessage) {
    let expected: Value = serde_json::from_str(&fixture(name)).unwrap();
    let found: Value = serde_json::from_str(&message.to_json()).unwrap();
    assert_eq!(found, expected, "{name}");
}

fn slide(label: &str, text: &str, reference: Option<&str>) -> SlideMessage {
    SlideMessage { label: label.into(), text: text.into(), reference: reference.map(str::to_owned) }
}

#[test]
fn messages_from_clients() {
    let read = |name| serde_json::from_str::<ClientMessage>(&fixture(name)).unwrap();
    let hello = ClientMessage::Hello {
        v: 1,
        device_id: "proiettore".into(),
        name: "Proiettore".into(),
        form: "projector".into(),
    };
    assert_eq!(read("hello"), hello);
    assert_eq!(read("command"), ClientMessage::Command { id: 2 });
    assert_eq!(read("query"), ClientMessage::Query { id: 4 });
    let newer = r#"{"type":"qualcosa_di_nuovo","x":1}"#;
    assert_eq!(serde_json::from_str::<ClientMessage>(newer).unwrap(), ClientMessage::Unknown);
}

#[test]
fn messages_to_clients() {
    let song = LiveMessage {
        kind: Some(Kind::Song),
        title: "Canto di esempio".into(),
        subtitle: "Autore di esempio".into(),
        slides: vec![
            slide("Strofa 1", "Qui va la prima riga,\npoi la seconda.", None),
            slide("Ritornello", "Una riga con gli accenti: perché, città.", None),
        ],
        index: 1,
    };
    let chapter = LiveMessage {
        kind: Some(Kind::Chapter),
        title: "Giovanni 3".into(),
        subtitle: "Bibbia di esempio".into(),
        slides: vec![slide("Versetto 1", "Qui comparirà il testo.", Some("Giovanni 3:1"))],
        index: 0,
    };
    let deleted = LiveMessage { kind: None, ..song.clone() };
    let state = |rev, black, live| StateMessage { rev, black, live };

    check(
        "welcome",
        &ServerMessage::Welcome { v: 1, role: Role::Viewer, state: state(0, false, None) },
    );
    check("state_song", &ServerMessage::State(state(42, false, Some(song.clone()))));
    check("state_black", &ServerMessage::State(state(43, true, Some(song))));
    check("state_chapter", &ServerMessage::State(state(44, false, Some(chapter))));
    check("state_deleted", &ServerMessage::State(state(45, false, Some(deleted))));
    check("state_empty", &ServerMessage::State(state(46, false, None)));
    let forbidden = Some(ErrorCode::Forbidden);
    check("result_forbidden", &ServerMessage::Result { id: 2, ok: false, error: forbidden });
    check("error_version", &ServerMessage::Error { error: ErrorCode::Version, v: 1 });
    check("error_hello_expected", &ServerMessage::Error { error: ErrorCode::HelloExpected, v: 1 });
}
