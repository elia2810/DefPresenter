//! Prova i lettori da riga di comando. Non fa parte dell'app.
//!
//! ```text
//! cargo run -p presenter_import -- <file o cartelle>
//! cargo run -p presenter_import -- --libreria prova.db <file o cartelle>
//! ```

use std::error::Error;
use std::path::PathBuf;
use std::process::ExitCode;
use std::time::Instant;

use presenter_core::Library;
use presenter_import::{
    BibleFile, BibleImport, Choice, Document, Import, SongOutcome, collect, read_file,
};

const HELP: &str = "\
Uso: importa [opzioni] <file o cartelle>

Senza --libreria mostra solo cosa c'è nei file.

  --libreria <file>    salva in questa libreria, creandola se non c'è
  --doppioni <scelta>  tieni, sostituisci oppure salta (predefinito: salta)
  --testo              mostra anche le slide dei canti";

fn main() -> ExitCode {
    match run() {
        Ok(()) => ExitCode::SUCCESS,
        Err(error) => {
            eprintln!("{error}");
            ExitCode::FAILURE
        }
    }
}

fn run() -> Result<(), Box<dyn Error>> {
    let (mut library, mut choice, mut show_text) = (None, Choice::Skip, false);
    let mut paths: Vec<PathBuf> = Vec::new();
    let mut arguments = std::env::args().skip(1);
    while let Some(argument) = arguments.next() {
        match argument.as_str() {
            "--libreria" => library = Some(arguments.next().ok_or(HELP)?),
            "--doppioni" => {
                choice = match arguments.next().as_deref() {
                    Some("tieni") => Choice::KeepBoth,
                    Some("sostituisci") => Choice::Replace,
                    Some("salta") => Choice::Skip,
                    _ => return Err(HELP.into()),
                }
            }
            "--testo" => show_text = true,
            option if option.starts_with("--") => return Err(HELP.into()),
            path => paths.push(path.into()),
        }
    }
    if paths.is_empty() {
        return Err(HELP.into());
    }

    let mut library = match library {
        Some(path) => Some(Library::open(path)?),
        None => None,
    };
    let mut songs = Vec::new();
    for path in collect(&paths)? {
        let start = Instant::now();
        match read_file(&path) {
            Ok(Document::Bible(file)) => {
                print_bible(&path, &file, start);
                if let Some(library) = &mut library {
                    let start = Instant::now();
                    BibleImport { path, file }.apply(library, &mut |_| true)?;
                    println!("  salvata in {:?}", start.elapsed());
                }
            }
            _ => songs.push(path),
        }
    }

    let scratch = Library::in_memory()?;
    let target = library.as_ref().unwrap_or(&scratch);
    let import = Import::read(&songs, target, &mut |_| true)?.expect("nessuno la annulla").songs;
    for entry in &import.entries {
        let name = entry.path.file_name().unwrap_or_default().to_string_lossy();
        let (state, song) = match &entry.outcome {
            SongOutcome::New(song) => ("nuovo", song),
            SongOutcome::Same(song) => ("già presente", song),
            SongOutcome::Different(song) => ("stesso titolo, testo diverso", song),
            SongOutcome::Failed(error) => {
                println!("{name}: {error}");
                continue;
            }
        };
        let slides = presenter_core::split_slides(&song.draft.text);
        println!("{name}: {} «{}», {} slide, {state}", song.format, song.draft.title, slides.len());
        for note in &song.notes {
            println!("  {note}");
        }
        if show_text {
            for slide in slides {
                println!("  [{}]\n    {}", slide.label, slide.text.replace('\n', "\n    "));
            }
        }
    }
    if let Some(library) = &mut library {
        let result = import.apply(library, &|_| choice, &[], &mut |_| true)?.unwrap_or_default();
        println!(
            "Canti: {} aggiunti, {} sostituiti, {} saltati, {} non entrati",
            result.added, result.replaced, result.skipped, result.failed
        );
    }
    Ok(())
}

fn print_bible(path: &std::path::Path, file: &BibleFile, start: Instant) {
    let bible = &file.bible;
    println!(
        "{}: {} «{}» ({}, {})",
        path.file_name().unwrap_or_default().to_string_lossy(),
        file.format,
        bible.name,
        bible.abbreviation,
        if bible.language.is_empty() { "lingua non indicata" } else { &bible.language }
    );
    println!(
        "  {} libri, {} capitoli, {} versetti, letta in {:?}",
        file.book_count(),
        file.chapter_count(),
        file.verse_count(),
        start.elapsed()
    );
    for problem in &file.problems {
        println!("  {problem}");
    }
}
