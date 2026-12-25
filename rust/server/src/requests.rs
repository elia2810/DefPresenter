//! Comandi e ricerche di chi ha il permesso. Leggono il database, quindi non
//! vanno chiamati dai thread della rete.

use presenter_core::{CommandError, Engine, Error};
use serde::Serialize;
use serde_json::Value;

use crate::protocol::{
    ActionMessage, BibleMessage, BookMessage, ChapterMessage, ErrorCode, QueryMessage,
    SongDetailsMessage, SongMessage,
};

pub type Reply = Result<Option<Value>, ErrorCode>;

pub fn command(engine: &Engine, action: ActionMessage, rev: Option<u64>) -> Reply {
    match engine.dispatch(action.into(), rev) {
        Ok(_) => Ok(None),
        Err(error) => Err(match error {
            CommandError::Stale => ErrorCode::Stale,
            CommandError::NothingLive => ErrorCode::NothingLive,
            CommandError::AtStart => ErrorCode::AtStart,
            CommandError::AtEnd => ErrorCode::AtEnd,
            CommandError::NoSuchSlide => ErrorCode::NotFound,
            CommandError::Library(error) => code(&error),
        }),
    }
}

pub fn query(engine: &Engine, query: QueryMessage) -> Reply {
    let library = engine.library();
    let found = match query {
        QueryMessage::Songs { text } => library.search_songs(&text).map(list::<_, SongMessage>),
        QueryMessage::Song { song_id } => {
            library.song(song_id).map(|s| json(&SongDetailsMessage::from(s)))
        }
        QueryMessage::Bibles => library.bibles().and_then(|bibles| {
            let active = library.active_bible()?.map(|b| b.id);
            let bibles: Vec<_> = bibles.into_iter().map(|b| BibleMessage::new(b, active)).collect();
            Ok(json(&bibles))
        }),
        QueryMessage::Books { bible_id: Some(id) } => library.books(id).map(list::<_, BookMessage>),
        QueryMessage::Books { bible_id: None } => {
            library.active_bible().and_then(|bible| match bible {
                Some(bible) => library.books(bible.id).map(list::<_, BookMessage>),
                None => Ok(Value::Array(Vec::new())),
            })
        }
        QueryMessage::Chapter { book_id, chapter } => library
            .chapter(book_id, chapter)
            .map(|c| json(&ChapterMessage::new(book_id, chapter, &c))),
    };
    found.map(Some).map_err(|e| code(&e))
}

fn list<T, M: Serialize + From<T>>(items: Vec<T>) -> Value {
    json(&items.into_iter().map(M::from).collect::<Vec<_>>())
}

fn json(value: &impl Serialize) -> Value {
    serde_json::to_value(value).expect("solo testi e numeri")
}

fn code(error: &Error) -> ErrorCode {
    match error {
        Error::NotFound => ErrorCode::NotFound,
        _ => ErrorCode::Internal,
    }
}
