//! Elenca gli schermi collegati. Con `--numeri` li mostra anche a video.

use std::time::Duration;

fn main() {
    for (number, screen) in (1..).zip(presenter_projector::screens()) {
        println!("{number}: {screen:?}");
    }
    if std::env::args().any(|a| a == "--numeri") {
        presenter_projector::show_numbers(Duration::from_secs(3));
        std::thread::sleep(Duration::from_secs(4));
    }
}
