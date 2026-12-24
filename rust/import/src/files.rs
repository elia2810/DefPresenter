use std::io;
use std::path::{Path, PathBuf};

/// I file da leggere, a partire da ciò che ha scelto l'utente.
///
/// Le cartelle si aprono, comprese quelle dentro. I file nascosti e quelli di
/// sistema si saltano, ma solo se nessuno li ha indicati uno per uno.
pub fn collect(paths: &[PathBuf]) -> io::Result<Vec<PathBuf>> {
    let mut files = Vec::new();
    for path in paths {
        if path.is_dir() {
            open_folder(path, &mut files)?;
        } else {
            files.push(path.clone());
        }
    }
    Ok(files)
}

fn open_folder(folder: &Path, files: &mut Vec<PathBuf>) -> io::Result<()> {
    let mut entries = std::fs::read_dir(folder)?.collect::<io::Result<Vec<_>>>()?;
    entries.sort_by_key(|e| e.file_name().to_string_lossy().to_lowercase());
    for entry in entries {
        let name = entry.file_name().to_string_lossy().to_lowercase();
        if name.starts_with('.') || matches!(name.as_str(), "thumbs.db" | "desktop.ini") {
            continue;
        }
        // Il tipo viene dalla cartella: i collegamenti non si seguono, così
        // non si gira mai in tondo.
        let kind = entry.file_type()?;
        if kind.is_dir() {
            open_folder(&entry.path(), files)?;
        } else if kind.is_file() {
            files.push(entry.path());
        }
    }
    Ok(())
}
