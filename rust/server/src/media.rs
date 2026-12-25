//! Le immagini e i video degli sfondi, per i telefoni che rispecchiano il
//! proiettore.
//!
//! Si dà solo ciò che è in uso adesso: i nomi stanno nello stato, e tutto il
//! resto della cartella, libreria compresa, non si può chiedere.

use std::io;
use std::path::Path;

use axum::body::{Body, Bytes};
use axum::http::{StatusCode, header};
use axum::response::{IntoResponse, Response};
use futures_util::stream::try_unfold;
use tokio::fs::File;
use tokio::io::AsyncReadExt;

/// Quanto si legge alla volta. Un video può essere grande e i telefoni tanti:
/// non sta mai tutto in memoria.
const PIECE: usize = 64 * 1024;

/// Vero per un nome semplice come `slide-12.mp4`. Lo stesso controllo c'è in
/// `packages/presenter_ui`.
pub fn is_name(name: &str) -> bool {
    let simple = |part: &str, dash: bool| {
        !part.is_empty()
            && part
                .bytes()
                .all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || (dash && b == b'-'))
    };
    name.split_once('.').is_some_and(|(stem, kind)| simple(stem, true) && simple(kind, false))
}

/// Il file `name`, se è tra quelli `in_use`.
pub async fn send(folder: &Path, name: &str, in_use: &[String]) -> Response {
    if !is_name(name) || !in_use.iter().any(|n| n == name) {
        return StatusCode::NOT_FOUND.into_response();
    }
    let Ok(file) = File::open(folder.join(name)).await else {
        return StatusCode::NOT_FOUND.into_response();
    };
    let Ok(size) = file.metadata().await.map(|m| m.len()) else {
        return StatusCode::NOT_FOUND.into_response();
    };
    let pieces = try_unfold(file, |mut file| async move {
        let mut piece = vec![0; PIECE];
        let read = file.read(&mut piece).await?;
        piece.truncate(read);
        Ok::<_, io::Error>((read > 0).then(|| (Bytes::from(piece), file)))
    });
    let headers = [
        (header::CONTENT_TYPE, "application/octet-stream".to_owned()),
        // Così il telefono sa se gli è arrivato tutto.
        (header::CONTENT_LENGTH, size.to_string()),
    ];
    (headers, Body::from_stream(pieces)).into_response()
}

#[cfg(test)]
mod tests {
    use super::is_name;

    #[test]
    fn only_simple_names() {
        assert!(is_name("slide-12.mp4"));
        for wrong in ["", "x", ".mp4", "x.", "../x.mp4", r"..\x.mp4", "a/b.mp4", "c:x.mp4", "a.b.c"]
        {
            assert!(!is_name(wrong), "{wrong}");
        }
    }
}
