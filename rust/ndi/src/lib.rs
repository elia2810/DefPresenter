//! Le slide in rete con NDI, per OBS e i mixer video.
//!
//! Riceve immagini già disegnate, con la trasparenza, e ripete l'ultima finché
//! qualcuno la guarda: chi riceve si aspetta un video, non una foto sola.
#![cfg(windows)]

mod library;

use std::collections::BTreeMap;
use std::sync::mpsc::{Receiver, Sender, channel};
use std::sync::{Arc, Condvar, Mutex, MutexGuard, PoisonError};
use std::thread::JoinHandle;
use std::time::Duration;

/// Immagini al secondo mentre qualcuno guarda.
const RATE: u32 = 30;

/// Ogni quanto si conta chi guarda, quando non guarda nessuno.
const IDLE: Duration = Duration::from_millis(250);

/// Ogni quanto si controlla se NDI è stato installato.
const SEARCH: Duration = Duration::from_secs(3);

/// Una slide: quattro byte per pixel, rosso, verde, blu e trasparenza, con i
/// colori non moltiplicati per la trasparenza.
pub struct Frame {
    width: u32,
    height: u32,
    rgba: Vec<u8>,
}

impl Frame {
    /// `None` se i pixel non sono quanti dovrebbero.
    pub fn new(width: u32, height: u32, rgba: Vec<u8>) -> Option<Self> {
        let right = (1..=8192).contains(&width)
            && (1..=8192).contains(&height)
            && rgba.len() == width as usize * height as usize * 4;
        right.then_some(Self { width, height, rgba })
    }
}

/// NDI, o quello finto dei test.
trait Library: Send + Sync {
    fn open(&self, name: &str) -> Option<Box<dyn Source>>;
}

/// Una sorgente che si vede in rete.
trait Source: Send {
    fn viewers(&self) -> u32;

    /// Ritorna quando è ora della prossima immagine.
    fn send(&self, frame: &Frame);
}

type Load = Box<dyn Fn() -> Option<Arc<dyn Library>> + Send>;

#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct State {
    /// NDI è installato su questo PC.
    pub installed: bool,
    /// Quanti guardano ogni output acceso, dato il suo id. Uno che non è partito
    /// non c'è.
    pub viewers: BTreeMap<String, u32>,
}

/// Le sorgenti NDI dell'app.
pub struct Ndi {
    shared: Arc<Shared>,
    worker: Option<JoinHandle<()>>,
}

struct Shared {
    inner: Mutex<Inner>,
    changed: Condvar,
}

#[derive(Default)]
struct Inner {
    /// Il nome in rete di ogni output acceso, dato il suo id.
    wanted: BTreeMap<String, String>,
    /// L'ultima immagine di ognuno. C'è anche prima che la sorgente parta.
    frames: BTreeMap<String, Arc<Frame>>,
    state: State,
    listeners: Vec<Sender<State>>,
    closing: bool,
}

impl Shared {
    fn lock(&self) -> MutexGuard<'_, Inner> {
        self.inner.lock().unwrap_or_else(PoisonError::into_inner)
    }
}

impl Inner {
    fn set(&mut self, change: impl FnOnce(&mut State)) {
        let before = self.state.clone();
        change(&mut self.state);
        if self.state != before {
            self.listeners.retain(|l| l.send(self.state.clone()).is_ok());
        }
    }
}

impl Default for Ndi {
    fn default() -> Self {
        Self::with(Box::new(library::load))
    }
}

impl Ndi {
    fn with(load: Load) -> Self {
        let shared = Arc::new(Shared { inner: Mutex::default(), changed: Condvar::new() });
        let worker = {
            let shared = shared.clone();
            std::thread::spawn(move || run(&shared, &load))
        };
        Self { shared, worker: Some(worker) }
    }

    /// Lo stato attuale, poi ogni cambio.
    pub fn subscribe(&self) -> Receiver<State> {
        let (sender, receiver) = channel();
        let mut inner = self.shared.lock();
        let _ = sender.send(inner.state.clone());
        inner.listeners.push(sender);
        receiver
    }

    /// Gli output accesi: il nome in rete, dato il loro id. Gli altri si fermano.
    pub fn set_sources(&self, sources: BTreeMap<String, String>) {
        let mut inner = self.shared.lock();
        inner.frames.retain(|id, _| sources.contains_key(id));
        inner.wanted = sources;
        self.shared.changed.notify_all();
    }

    /// Cosa si vede adesso su un output.
    pub fn show(&self, id: &str, frame: Frame) {
        let mut inner = self.shared.lock();
        if inner.wanted.contains_key(id) {
            inner.frames.insert(id.to_owned(), Arc::new(frame));
            self.shared.changed.notify_all();
        }
    }
}

impl Drop for Ndi {
    fn drop(&mut self) {
        self.shared.lock().closing = true;
        self.shared.changed.notify_all();
        if let Some(worker) = self.worker.take() {
            let _ = worker.join();
        }
    }
}

/// Aspetta NDI, poi tiene un thread per ogni sorgente.
fn run(shared: &Arc<Shared>, load: &Load) {
    let library = loop {
        if let Some(library) = load() {
            break library;
        }
        let inner = shared.lock();
        if inner.closing {
            return;
        }
        let wait = shared.changed.wait_timeout(inner, SEARCH);
        let (inner, _) = wait.unwrap_or_else(PoisonError::into_inner);
        if inner.closing {
            return;
        }
    };
    shared.lock().set(|state| state.installed = true);
    let mut running = BTreeMap::<String, (String, JoinHandle<()>)>::new();
    loop {
        let inner = shared.lock();
        // Un thread si ferma da solo quando il suo output sparisce o cambia nome.
        let old: Vec<_> = running
            .iter()
            .filter(|(id, (name, thread))| {
                inner.closing || inner.wanted.get(*id) != Some(name) || thread.is_finished()
            })
            .map(|(id, _)| id.clone())
            .collect();
        if !old.is_empty() {
            drop(inner);
            for id in old {
                if let Some((_, thread)) = running.remove(&id) {
                    let _ = thread.join();
                }
                shared.lock().set(|state| {
                    state.viewers.remove(&id);
                });
            }
            continue;
        }
        if inner.closing {
            return;
        }
        let new: Vec<_> = inner
            .wanted
            .iter()
            .filter(|(id, _)| !running.contains_key(*id))
            .map(|(id, name)| (id.clone(), name.clone()))
            .collect();
        for (id, name) in new {
            let thread = {
                let (shared, library) = (shared.clone(), library.clone());
                let (id, name) = (id.clone(), name.clone());
                std::thread::spawn(move || broadcast(&shared, &*library, &id, &name))
            };
            running.insert(id, (name, thread));
        }
        // Se una sorgente non parte si riprova dopo un poco.
        let _wait = shared.changed.wait_timeout(inner, SEARCH);
    }
}

fn broadcast(shared: &Shared, library: &dyn Library, id: &str, name: &str) {
    let Some(source) = library.open(name) else { return };
    let mut sent: Option<Arc<Frame>> = None;
    loop {
        let viewers = source.viewers();
        let mut inner = shared.lock();
        if inner.closing || inner.wanted.get(id).map(String::as_str) != Some(name) {
            return;
        }
        inner.set(|state| {
            state.viewers.insert(id.to_owned(), viewers);
        });
        let frame = inner.frames.get(id).cloned();
        // Una slide nuova si manda anche se non guarda nessuno: chi arriva dopo
        // la riceve subito da NDI.
        let new = match (&frame, &sent) {
            (Some(frame), Some(sent)) => !Arc::ptr_eq(frame, sent),
            (frame, _) => frame.is_some(),
        };
        match frame {
            Some(frame) if new || viewers > 0 => {
                drop(inner);
                source.send(&frame);
                sent = Some(frame);
            }
            _ => drop(shared.changed.wait_timeout(inner, IDLE)),
        }
    }
}

#[cfg(test)]
mod tests {
    use std::sync::atomic::{AtomicBool, AtomicU32, Ordering};
    use std::time::Instant;

    use super::*;

    #[derive(Default)]
    struct Fake {
        viewers: Arc<AtomicU32>,
        broken: AtomicBool,
        /// "apre X", "chiude X", e il primo byte di ogni immagine.
        log: Arc<Mutex<Vec<String>>>,
    }

    struct FakeSource(String, Arc<AtomicU32>, Arc<Mutex<Vec<String>>>);

    impl Library for Fake {
        fn open(&self, name: &str) -> Option<Box<dyn Source>> {
            if self.broken.load(Ordering::SeqCst) {
                return None;
            }
            self.log.lock().unwrap().push(format!("apre {name}"));
            Some(Box::new(FakeSource(name.into(), self.viewers.clone(), self.log.clone())))
        }
    }

    impl Source for FakeSource {
        fn viewers(&self) -> u32 {
            self.1.load(Ordering::SeqCst)
        }

        fn send(&self, frame: &Frame) {
            self.2.lock().unwrap().push(format!("{} {}", self.0, frame.rgba[0]));
            std::thread::sleep(Duration::from_millis(5));
        }
    }

    impl Drop for FakeSource {
        fn drop(&mut self) {
            self.2.lock().unwrap().push(format!("chiude {}", self.0));
        }
    }

    fn frame(color: u8) -> Frame {
        Frame::new(2, 1, vec![color; 8]).unwrap()
    }

    fn sources(names: &[(&str, &str)]) -> BTreeMap<String, String> {
        names.iter().map(|(id, name)| ((*id).into(), (*name).into())).collect()
    }

    fn until(what: &str, check: impl Fn() -> bool) {
        let end = Instant::now() + Duration::from_secs(5);
        while !check() {
            assert!(Instant::now() < end, "mai successo: {what}");
            std::thread::sleep(Duration::from_millis(5));
        }
    }

    fn start(fake: &Arc<Fake>) -> Ndi {
        let library: Arc<dyn Library> = fake.clone();
        Ndi::with(Box::new(move || Some(library.clone())))
    }

    #[test]
    fn a_new_slide_is_sent_once_and_repeated_only_while_someone_watches() {
        let fake = Arc::new(Fake::default());
        let log = || fake.log.lock().unwrap().clone();
        let ndi = start(&fake);
        ndi.set_sources(sources(&[("a", "Diretta")]));
        ndi.show("a", frame(1));
        until("la prima slide", || log().contains(&"Diretta 1".into()));
        std::thread::sleep(Duration::from_millis(60));
        assert_eq!(log(), ["apre Diretta", "Diretta 1"]);

        fake.viewers.store(2, Ordering::SeqCst);
        until("si ripete", || log().iter().filter(|l| *l == "Diretta 1").count() > 5);
        assert_eq!(ndi.shared.lock().state.viewers["a"], 2);
        ndi.show("a", frame(9));
        until("la slide nuova", || log().last().is_some_and(|l| l == "Diretta 9"));
        drop(ndi);
        assert_eq!(log().last().unwrap(), "chiude Diretta");
    }

    #[test]
    fn renaming_or_removing_an_output_closes_its_source() {
        let fake = Arc::new(Fake::default());
        let log = || fake.log.lock().unwrap().clone();
        let ndi = start(&fake);
        ndi.set_sources(sources(&[("a", "Uno"), ("b", "Due")]));
        ndi.show("a", frame(1));
        until("partono", || log().iter().filter(|l| l.starts_with("apre")).count() == 2);
        until("la slide", || log().contains(&"Uno 1".into()));
        ndi.set_sources(sources(&[("a", "Tre")]));
        until("il nome nuovo, con la slide di prima", || log().contains(&"Tre 1".into()));
        until("gli altri si chiudono", || {
            let log = log();
            log.contains(&"chiude Uno".into()) && log.contains(&"chiude Due".into())
        });
        until("lo stato", || ndi.shared.lock().state.viewers.len() == 1);
        // Un output che non c'è più non riceve nulla.
        ndi.show("b", frame(3));
        assert!(!ndi.shared.lock().frames.contains_key("b"));
    }

    #[test]
    fn without_ndi_it_waits_and_closes_at_once() {
        let ndi = Ndi::with(Box::new(|| None));
        ndi.set_sources(sources(&[("a", "Uno")]));
        ndi.show("a", frame(1));
        assert_eq!(ndi.subscribe().recv().unwrap(), State::default());
        let start = Instant::now();
        drop(ndi);
        assert!(start.elapsed() < Duration::from_secs(1));
    }

    #[test]
    fn a_source_that_does_not_start_is_not_in_the_state() {
        let fake = Arc::new(Fake::default());
        fake.broken.store(true, Ordering::SeqCst);
        let ndi = start(&fake);
        let states = ndi.subscribe();
        ndi.set_sources(sources(&[("a", "Uno")]));
        until("NDI c'è", || ndi.shared.lock().state.installed);
        std::thread::sleep(Duration::from_millis(100));
        let seen: Vec<_> = states.try_iter().collect();
        assert!(seen.iter().all(|state| state.viewers.is_empty()), "{seen:?}");
    }

    #[test]
    fn the_pixels_must_all_be_there() {
        assert!(Frame::new(2, 2, vec![0; 16]).is_some());
        assert!(Frame::new(2, 2, vec![0; 15]).is_none());
        assert!(Frame::new(0, 2, vec![]).is_none());
        assert!(Frame::new(100_000, 1, vec![0; 400_000]).is_none());
    }
}
