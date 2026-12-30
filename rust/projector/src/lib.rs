//! Le finestre del proiettore: per ogni output un altro processo della stessa app,
//! sullo schermo scelto dall'utente (decisione 001).
//!
//! Se un processo muore si riapre da solo. Se uno schermo viene scollegato la
//! regia lo viene a sapere, e tutto riprende quando torna.
#![cfg(windows)]

mod numbers;
mod screens;
mod system;

use std::collections::BTreeMap;
use std::io;
use std::process::Child;
use std::sync::mpsc::{Receiver, RecvTimeoutError, Sender, channel};
use std::sync::{Arc, Mutex, PoisonError};
use std::thread::JoinHandle;
use std::time::{Duration, Instant};

pub use numbers::show_numbers;
pub use screens::{Screen, list as screens, set_window_title};
pub use system::Windows;

/// Dove si trova la finestra di un output.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Status {
    /// Si sta aprendo, anche dopo una chiusura improvvisa.
    Opening,
    Showing,
    /// Lo schermo scelto non è collegato.
    Disconnected,
    /// Sullo schermo scelto c'è la regia: aprirsi lì la coprirebbe.
    OnControlScreen,
    Failed(String),
}

#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct State {
    /// Gli schermi collegati, da sinistra a destra.
    pub screens: Vec<Screen>,
    /// Gli output accesi, dato il loro id.
    pub outputs: BTreeMap<String, Status>,
}

/// Ciò che serve da Windows. Nei test se ne usa uno finto.
pub trait System: Send + 'static {
    fn screens(&mut self) -> Vec<Screen>;
    /// Apre la finestra di un output sullo schermo con questo id.
    fn open(&mut self, output: &str, screen: &str) -> io::Result<Child>;
    /// Impedisce a PC e schermi di spegnersi. Si chiama sempre dallo stesso
    /// thread.
    fn keep_awake(&mut self, awake: bool);
}

type Listeners = Arc<Mutex<(State, Vec<Sender<State>>)>>;

/// Lo schermo di ogni output, dato il suo id.
type Targets = BTreeMap<String, String>;

/// Tiene aperte le finestre del proiettore. Eliminandolo le chiude.
pub struct Projector {
    targets: Option<Sender<Targets>>,
    listeners: Listeners,
    thread: Option<JoinHandle<()>>,
}

/// Ogni quanto si controlla che il processo sia vivo.
const TICK: Duration = Duration::from_millis(100);
/// Ogni quanti controlli si guardano anche gli schermi.
const SCREENS_EVERY: u32 = 5;
/// Un processo che muore prima di così ha un problema: si riprova con calma.
const HEALTHY: Duration = Duration::from_secs(10);
const LONGEST_WAIT: Duration = Duration::from_secs(5);

impl Projector {
    pub fn new(system: impl System) -> io::Result<Self> {
        let (sender, targets) = channel();
        let listeners = Listeners::default();
        let mut keeper =
            Keeper { system, listeners: listeners.clone(), windows: BTreeMap::new(), awake: false };
        let thread = std::thread::Builder::new()
            .name("proiettore".into())
            .spawn(move || keeper.run(&targets))?;
        Ok(Self { targets: Some(sender), listeners, thread: Some(thread) })
    }

    /// Lo schermo di ogni output, dato il suo id. Chi non c'è si chiude.
    pub fn show_on(&self, screens: BTreeMap<String, String>) {
        if let Some(targets) = &self.targets {
            let _ = targets.send(screens);
        }
    }

    /// Riceve subito lo stato attuale, poi ogni cambio.
    pub fn subscribe(&self) -> Receiver<State> {
        let (sender, receiver) = channel();
        let mut listeners = self.listeners.lock().unwrap_or_else(PoisonError::into_inner);
        let _ = sender.send(listeners.0.clone());
        listeners.1.push(sender);
        receiver
    }
}

impl Drop for Projector {
    fn drop(&mut self) {
        // Senza chi manda, il thread chiude le finestre e finisce.
        self.targets = None;
        if let Some(thread) = self.thread.take() {
            let _ = thread.join();
        }
    }
}

struct Keeper<S> {
    system: S,
    listeners: Listeners,
    windows: BTreeMap<String, Window>,
    awake: bool,
}

impl<S: System> Keeper<S> {
    fn run(&mut self, targets: &Receiver<Targets>) {
        let mut screens = self.system.screens();
        let mut ticks = 0;
        loop {
            let system = &mut self.system;
            let outputs: BTreeMap<_, _> = self
                .windows
                .iter_mut()
                .map(|(id, window)| (id.clone(), window.step(id, system, &screens)))
                .collect();
            self.set_awake(outputs.values().any(|status| *status == Status::Showing));
            self.publish(State { screens: screens.clone(), outputs });
            match targets.recv_timeout(TICK) {
                Ok(targets) => self.aim(targets),
                Err(RecvTimeoutError::Timeout) => {}
                Err(RecvTimeoutError::Disconnected) => break,
            }
            ticks += 1;
            if ticks % SCREENS_EVERY == 0 {
                screens = self.system.screens();
            }
        }
        self.windows.clear();
        self.set_awake(false);
    }

    /// Chi resta sullo stesso schermo non si tocca: le slide non lampeggiano.
    fn aim(&mut self, targets: Targets) {
        self.windows.retain(|id, window| targets.get(id) == Some(&window.target));
        for (id, target) in targets {
            self.windows.entry(id).or_insert_with(|| Window::new(target));
        }
    }

    fn set_awake(&mut self, awake: bool) {
        if self.awake != awake {
            self.awake = awake;
            self.system.keep_awake(awake);
        }
    }

    fn publish(&self, state: State) {
        let mut listeners = self.listeners.lock().unwrap_or_else(PoisonError::into_inner);
        if listeners.0 != state {
            listeners.1.retain(|l| l.send(state.clone()).is_ok());
            listeners.0 = state;
        }
    }
}

/// La finestra di un output. Eliminandola si chiude.
struct Window {
    target: String,
    process: Option<(Child, Instant)>,
    /// Quante volte di fila il processo è morto quasi subito.
    failures: u32,
    retry_at: Instant,
    error: Option<String>,
}

impl Window {
    fn new(target: String) -> Self {
        Self { target, process: None, failures: 0, retry_at: Instant::now(), error: None }
    }

    /// Porta il processo dove dovrebbe essere e dice com'è andata.
    fn step(&mut self, output: &str, system: &mut impl System, screens: &[Screen]) -> Status {
        self.notice_death();
        let screen = screens.iter().find(|s| s.id == self.target);
        if self.process.is_none()
            && let Some(screen) = screen
        {
            // Solo per aprirla: una finestra già aperta non si chiude perché
            // qualcuno ci trascina sopra la regia.
            if screen.control {
                return Status::OnControlScreen;
            }
            if Instant::now() >= self.retry_at {
                match system.open(output, &self.target) {
                    Ok(process) => self.process = Some((process, Instant::now())),
                    Err(error) => self.fail(error.to_string()),
                }
            }
        }
        match (screen, &self.process, &self.error) {
            // La finestra si nasconde da sola e torna quando torna lo schermo.
            (None, ..) => Status::Disconnected,
            (_, Some(_), _) => Status::Showing,
            (_, None, Some(error)) => Status::Failed(error.clone()),
            (_, None, None) => Status::Opening,
        }
    }

    fn notice_death(&mut self) {
        let Some((process, opened)) = &mut self.process else { return };
        if matches!(process.try_wait(), Ok(None)) {
            if opened.elapsed() >= HEALTHY {
                self.failures = 0;
                self.error = None;
            }
            return;
        }
        let healthy = opened.elapsed() >= HEALTHY;
        self.process = None;
        if healthy {
            self.failures = 0;
            self.retry_at = Instant::now();
        } else if self.failures == 0 {
            // La prima volta si riapre subito: di solito basta.
            self.failures = 1;
            self.retry_at = Instant::now();
        } else {
            self.fail("la finestra del proiettore si chiude appena aperta".into());
        }
    }

    fn fail(&mut self, error: String) {
        self.failures += 1;
        let wait = Duration::from_millis(250) * 2u32.pow(self.failures.min(8));
        self.retry_at = Instant::now() + wait.min(LONGEST_WAIT);
        self.error = Some(error);
    }
}

impl Drop for Window {
    fn drop(&mut self) {
        if let Some((mut process, _)) = self.process.take() {
            let _ = process.kill();
            let _ = process.wait();
        }
    }
}
