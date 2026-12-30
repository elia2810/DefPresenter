//! La libreria NDI installata sul PC. Non sta nell'app né nel repo: si carica da
//! dove l'ha messa il suo programma di installazione (decisione 006).
//!
//! Le strutture sono quelle dei file `Processing.NDI.*.h`, che Vizrt pubblica con
//! licenza MIT.

use std::ffi::{CString, c_char, c_int, c_void};
use std::path::PathBuf;
use std::ptr::{null, null_mut};
use std::sync::Arc;

use windows::Win32::Foundation::HMODULE;
use windows::Win32::System::LibraryLoader::{
    GetProcAddress, LOAD_LIBRARY_SEARCH_DEFAULT_DIRS, LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR,
    LoadLibraryExW,
};
use windows::Win32::System::Registry::{HKEY_LOCAL_MACHINE, RRF_RT_REG_SZ, RegGetValueW};
use windows::core::{HSTRING, PCSTR, s, w};

use crate::{Frame, Library, Source};

const FILE: &str = "Processing.NDI.Lib.x64.dll";

/// La più nuova per prima.
const FOLDERS: [&str; 2] = ["NDI_RUNTIME_DIR_V6", "NDI_RUNTIME_DIR_V5"];

#[repr(C)]
struct SendCreate {
    name: *const c_char,
    groups: *const c_char,
    clock_video: bool,
    clock_audio: bool,
}

#[repr(C)]
struct VideoFrame {
    width: c_int,
    height: c_int,
    four_cc: u32,
    rate_n: c_int,
    rate_d: c_int,
    aspect: f32,
    format: c_int,
    timecode: i64,
    data: *const u8,
    stride: c_int,
    metadata: *const c_char,
    timestamp: i64,
}

const RGBA: u32 = u32::from_le_bytes(*b"RGBA");
const PROGRESSIVE: c_int = 1;
/// L'ora la mette NDI.
const SYNTHESIZE: i64 = i64::MAX;

type Instance = *mut c_void;

type Initialize = unsafe extern "C" fn() -> bool;
type Create = unsafe extern "C" fn(*const SendCreate) -> Instance;
type Destroy = unsafe extern "C" fn(Instance);
type SendVideo = unsafe extern "C" fn(Instance, *const VideoFrame);
type Connections = unsafe extern "C" fn(Instance, u32) -> c_int;

#[derive(Clone, Copy)]
struct Functions {
    create: Create,
    destroy: Destroy,
    send: SendVideo,
    connections: Connections,
}

/// NDI, già caricato. Resta in memoria finché l'app è aperta.
struct Installed(Functions);

/// Dov'è installato. Si guarda anche nel registro: chi lo installa con l'app
/// aperta non deve riaprirla.
fn file() -> Option<PathBuf> {
    FOLDERS
        .into_iter()
        .flat_map(|name| [std::env::var_os(name).map(PathBuf::from), registry(name)])
        .flatten()
        .map(|folder| folder.join(FILE))
        // Solo un percorso intero: mai cercare la libreria altrove.
        .find(|file| file.is_absolute() && file.is_file())
}

fn registry(name: &str) -> Option<PathBuf> {
    let mut buffer = [0u16; 1024];
    let mut size = size_of_val(&buffer) as u32;
    // SAFETY: `size` è la grandezza vera di `buffer`, in byte.
    let found = unsafe {
        RegGetValueW(
            HKEY_LOCAL_MACHINE,
            w!(r"SYSTEM\CurrentControlSet\Control\Session Manager\Environment"),
            &HSTRING::from(name),
            RRF_RT_REG_SZ,
            None,
            Some(buffer.as_mut_ptr().cast()),
            Some(&mut size),
        )
    };
    found.ok().ok()?;
    let text = buffer.split(|c| *c == 0).next().unwrap_or_default();
    let text = String::from_utf16_lossy(text);
    (!text.is_empty()).then(|| text.into())
}

pub(crate) fn load() -> Option<Arc<dyn Library>> {
    let file = file()?;
    // SAFETY: è la libreria NDI installata, con il suo percorso intero. Non si
    // scarica mai, quindi le funzioni restano valide.
    let functions = unsafe {
        let flags = LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_DEFAULT_DIRS;
        let module = LoadLibraryExW(&HSTRING::from(file.as_path()), None, flags).ok()?;
        functions(module)
    };
    functions.map(|f| Arc::new(Installed(f)) as Arc<dyn Library>)
}

/// `None` se manca una funzione, o se il processore è troppo vecchio per NDI.
///
/// # Safety
/// `module` è la libreria NDI.
unsafe fn functions(module: HMODULE) -> Option<Functions> {
    type Any = unsafe extern "system" fn() -> isize;
    let find = |name: PCSTR| unsafe { GetProcAddress(module, name) };
    // SAFETY: i tipi sono quelli dichiarati in `Processing.NDI.Send.h`.
    unsafe {
        let initialize = std::mem::transmute::<Any, Initialize>(find(s!("NDIlib_initialize"))?);
        let functions = Functions {
            create: std::mem::transmute::<Any, Create>(find(s!("NDIlib_send_create"))?),
            destroy: std::mem::transmute::<Any, Destroy>(find(s!("NDIlib_send_destroy"))?),
            send: std::mem::transmute::<Any, SendVideo>(find(s!("NDIlib_send_send_video_v2"))?),
            connections: std::mem::transmute::<Any, Connections>(find(s!(
                "NDIlib_send_get_no_connections"
            ))?),
        };
        initialize().then_some(functions)
    }
}

impl Library for Installed {
    fn open(&self, name: &str) -> Option<Box<dyn Source>> {
        let name = CString::new(name).ok()?;
        let settings = SendCreate {
            name: name.as_ptr(),
            groups: null(),
            // È NDI a tenere il ritmo: chi manda aspetta il suo turno.
            clock_video: true,
            clock_audio: false,
        };
        // SAFETY: `settings` e `name` vivono fino alla fine della chiamata.
        let instance = unsafe { (self.0.create)(&settings) };
        if instance.is_null() {
            return None;
        }
        Some(Box::new(Sender { functions: self.0, instance }))
    }
}

struct Sender {
    functions: Functions,
    instance: Instance,
}

// SAFETY: NDI accetta chiamate da qualsiasi thread, e questo ne usa uno alla volta.
unsafe impl Send for Sender {}

impl Source for Sender {
    fn viewers(&self) -> u32 {
        // SAFETY: `instance` è valida finché non passa `drop`.
        let count = unsafe { (self.functions.connections)(self.instance, 0) };
        count.try_into().unwrap_or(0)
    }

    fn send(&self, frame: &Frame) {
        let video = VideoFrame {
            width: frame.width as c_int,
            height: frame.height as c_int,
            four_cc: RGBA,
            rate_n: crate::RATE as c_int,
            rate_d: 1,
            aspect: 0.0,
            format: PROGRESSIVE,
            timecode: SYNTHESIZE,
            data: frame.rgba.as_ptr(),
            stride: (frame.width * 4) as c_int,
            metadata: null(),
            timestamp: 0,
        };
        // SAFETY: `Frame::new` controlla che i pixel ci siano tutti, e questa
        // funzione li ha già copiati quando ritorna.
        unsafe { (self.functions.send)(self.instance, &video) }
    }
}

impl Drop for Sender {
    fn drop(&mut self) {
        // SAFETY: nessuno la usa più.
        unsafe { (self.functions.destroy)(self.instance) }
        self.instance = null_mut();
    }
}

#[cfg(test)]
mod tests {
    use std::mem::offset_of;

    use super::*;

    /// Se una misura cambiasse, NDI leggerebbe i pixel dal posto sbagliato.
    #[test]
    fn the_structures_match_the_headers() {
        assert_eq!(size_of::<SendCreate>(), 24);
        assert_eq!(offset_of!(SendCreate, clock_video), 16);
        assert_eq!(offset_of!(VideoFrame, four_cc), 8);
        assert_eq!(offset_of!(VideoFrame, format), 24);
        assert_eq!(offset_of!(VideoFrame, timecode), 32);
        assert_eq!(offset_of!(VideoFrame, data), 40);
        assert_eq!(offset_of!(VideoFrame, stride), 48);
        assert_eq!(offset_of!(VideoFrame, metadata), 56);
        assert_eq!(size_of::<VideoFrame>(), 72);
        assert_eq!(RGBA, 0x4142_4752);
    }
}
