//! La finestra del proiettore: un secondo processo della stessa app, sullo
//! schermo scelto dall'utente (decisione 001).
//!
//! Se il processo muore si riapre da solo. Se lo schermo viene scollegato la
//! regia lo viene a sapere, e tutto riprende quando torna.
#![cfg(windows)]

mod numbers;
mod screens;
mod system;

use std::io;
use std::process::Child;
use std::sync::mpsc::{Receiver, RecvTimeoutError, Sender, channel};
use std::sync::{Arc, Mutex, PoisonError};
use std::thread::JoinHandle;
use std::time::{Duration, Instant};

pub use numbers::show_numbers;
pub use screens::{Screen, list as screens, set_window_title};
pub use system::Windows;

/// Dove si trova la finestra del proiettore.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub enum Status {
    /// Nessuno schermo scelto, o proiettore spento.
    #[default]
    Off,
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
    pub status: Status,
}

/// Ciò che serve da Windows. Nei test se ne usa uno finto.
pub trait System: Send + 'static {
    fn screens(&mut self) -> Vec<Screen>;
    /// Apre la finestra del proiettore sullo schermo con questo id.
    fn open(&mut self, screen: &str) -> io::Result<Child>;
    /// Impedisce a PC e schermi di spegnersi. Si chiama sempre dallo stesso
    /// thread.
    fn keep_awake(&mut self, awake: bool);
}

type Listeners = Arc<Mutex<(State, Vec<Sender<State>>)>>;

/// Tiene aperta la finestra del proiettore. Eliminandolo la chiude.
pub struct Projector {
    target: Option<Sender<Option<String>>>,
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
        let (target, targets) = channel();
        let listeners = Listeners::default();
        let mut keeper = Keeper {
            system,
            listeners: listeners.clone(),
            target: None,
            process: None,
            failures: 0,
            retry_at: Instant::now(),
            error: None,
            awake: false,
        };
        let thread = std::thread::Builder::new()
            .name("proiettore".into())
            .spawn(move || keeper.run(&targets))?;
        Ok(Self { target: Some(target), listeners, thread: Some(thread) })
    }

    /// Mostra le slide sullo schermo con questo id, o su nessuno.
    pub fn show_on(&self, screen: Option<String>) {
        if let Some(target) = &self.target {
            let _ = target.send(screen);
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
        // Senza chi manda, il thread chiude la finestra e finisce.
        self.target = None;
        if let Some(thread) = self.thread.take() {
            let _ = thread.join();
        }
    }
}

struct Keeper<S> {
    system: S,
    listeners: Listeners,
    target: Option<String>,
    process: Option<(Child, Instant)>,
    /// Quante volte di fila il processo è morto quasi subito.
    failures: u32,
    retry_at: Instant,
    error: Option<String>,
    awake: bool,
}

impl<S: System> Keeper<S> {
    fn run(&mut self, targets: &Receiver<Option<String>>) {
        let mut screens = self.system.screens();
        let mut ticks = 0;
        loop {
            let status = self.step(&screens);
            self.set_awake(status == Status::Showing);
            self.publish(State { screens: screens.clone(), status });
            match targets.recv_timeout(TICK) {
                Ok(target) => {
                    if target != self.target {
                        self.close();
                        self.target = target;
                        self.failures = 0;
                        self.retry_at = Instant::now();
                        self.error = None;
                    }
                }
                Err(RecvTimeoutError::Timeout) => {}
                Err(RecvTimeoutError::Disconnected) => break,
            }
            ticks += 1;
            if ticks % SCREENS_EVERY == 0 {
                screens = self.system.screens();
            }
        }
        self.close();
        self.set_awake(false);
    }

    /// Porta il processo dove dovrebbe essere e dice com'è andata.
    fn step(&mut self, screens: &[Screen]) -> Status {
        self.notice_death();
        let Some(target) = &self.target else { return Status::Off };
        let screen = screens.iter().find(|s| s.id == *target);
        if self.process.is_none()
            && let Some(screen) = screen
        {
            // Solo per aprirla: una finestra già aperta non si chiude perché
            // qualcuno ci trascina sopra la regia.
            if screen.control {
                return Status::OnControlScreen;
            }
            if Instant::now() >= self.retry_at {
                match self.system.open(target) {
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

    fn close(&mut self) {
        if let Some((mut process, _)) = self.process.take() {
            let _ = process.kill();
            let _ = process.wait();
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
