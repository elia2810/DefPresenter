//! Il guardiano della finestra, con schermi finti e processi veri.
#![cfg(windows)]

use std::collections::BTreeMap;
use std::io;
use std::process::{Child, Command, Stdio};
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};

use presenter_projector::{Projector, Screen, State, Status, System};

#[derive(Default)]
struct Desk {
    screens: Vec<Screen>,
    /// Lo schermo e il processo di ogni finestra aperta finora.
    opened: Vec<(String, u32)>,
    /// L'output di ognuna.
    outputs: Vec<String>,
    awake: bool,
    refuses: bool,
    /// Le finestre si chiudono appena aperte.
    fragile: bool,
}

#[derive(Clone, Default)]
struct Fake(Arc<Mutex<Desk>>);

impl System for Fake {
    fn screens(&mut self) -> Vec<Screen> {
        self.0.lock().unwrap().screens.clone()
    }

    fn open(&mut self, output: &str, screen: &str) -> io::Result<Child> {
        let mut desk = self.0.lock().unwrap();
        if desk.refuses {
            return Err(io::Error::other("file mancante"));
        }
        let seconds = if desk.fragile { "0" } else { "60" };
        let process = Command::new("ping")
            .args(["-n", seconds, "127.0.0.1"])
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .spawn()?;
        desk.opened.push((screen.into(), process.id()));
        desk.outputs.push(output.into());
        Ok(process)
    }

    fn keep_awake(&mut self, awake: bool) {
        self.0.lock().unwrap().awake = awake;
    }
}

fn screen(id: &str, x: i32, control: bool) -> Screen {
    Screen { id: id.into(), x, width: 1920, height: 1080, control, ..Default::default() }
}

fn start() -> (Fake, Projector) {
    let fake = Fake::default();
    fake.0.lock().unwrap().screens = vec![screen("regia", 0, true), screen("sala", 1920, false)];
    let projector = Projector::new(fake.clone()).unwrap();
    (fake, projector)
}

/// Aspetta finché lo stato è quello giusto.
fn wait(projector: &Projector, what: &str, right: impl Fn(&State) -> bool) {
    let states = projector.subscribe();
    let end = Instant::now() + Duration::from_secs(8);
    while let Ok(state) = states.recv_timeout(end.saturating_duration_since(Instant::now())) {
        if right(&state) {
            return;
        }
    }
    panic!("non succede: {what}");
}

fn wait_status(projector: &Projector, status: &Status) {
    wait(projector, &format!("{status:?}"), |s| s.outputs.get("tv") == Some(status));
}

/// L'output "tv" su questo schermo, e nessun altro.
fn tv_on(screen: &str) -> BTreeMap<String, String> {
    BTreeMap::from([("tv".into(), screen.into())])
}

fn running(process: u32) -> bool {
    let filter = format!("PID eq {process}");
    let output = Command::new("tasklist").args(["/NH", "/FI", &filter]).output().unwrap();
    String::from_utf8_lossy(&output.stdout).contains(&process.to_string())
}

fn kill(process: u32) {
    let id = process.to_string();
    assert!(Command::new("taskkill").args(["/F", "/PID", &id]).output().unwrap().status.success());
}

impl Fake {
    fn opened(&self) -> Vec<(String, u32)> {
        self.0.lock().unwrap().opened.clone()
    }

    fn awake(&self) -> bool {
        self.0.lock().unwrap().awake
    }
}

#[test]
fn opens_reopens_and_closes() {
    let (fake, projector) = start();
    wait(&projector, "due schermi", |s| s.screens.len() == 2 && s.outputs.is_empty());
    assert!(!fake.awake());

    projector.show_on(tv_on("sala"));
    wait_status(&projector, &Status::Showing);
    let first = fake.opened()[0].clone();
    assert_eq!(first.0, "sala");

    // Il processo muore: se ne apre subito un altro.
    kill(first.1);
    let end = Instant::now() + Duration::from_secs(3);
    while fake.opened().len() < 2 && Instant::now() < end {
        std::thread::sleep(Duration::from_millis(20));
    }
    wait_status(&projector, &Status::Showing);
    let second = fake.opened()[1].1;
    assert!(running(second));
    assert!(fake.awake());

    // Chiedere lo stesso schermo non lo fa lampeggiare.
    projector.show_on(tv_on("sala"));
    std::thread::sleep(Duration::from_millis(300));
    assert_eq!(fake.opened().len(), 2);

    projector.show_on(BTreeMap::new());
    wait(&projector, "tutto spento", |s| s.outputs.is_empty());
    assert!(!running(second));
    assert!(!fake.awake());
}

#[test]
fn every_output_has_its_own_window() {
    let (fake, projector) = start();
    fake.0.lock().unwrap().screens.push(screen("atrio", 3840, false));
    let both = |second: &str| {
        BTreeMap::from([("tv".into(), "sala".into()), ("tv2".into(), second.into())])
    };
    let showing = |state: &State| {
        state.outputs.len() == 2 && state.outputs.values().all(|s| *s == Status::Showing)
    };
    projector.show_on(both("atrio"));
    wait(&projector, "due finestre", showing);
    assert_eq!(fake.0.lock().unwrap().outputs, ["tv", "tv2"]);
    let (first, second) = (fake.opened()[0].clone(), fake.opened()[1].clone());

    // Uno schermo sparito non tocca l'altro output.
    let atrio = fake.0.lock().unwrap().screens.pop().unwrap();
    wait(&projector, "uno solo", |s| {
        s.outputs["tv"] == Status::Showing && s.outputs["tv2"] == Status::Disconnected
    });
    fake.0.lock().unwrap().screens.push(atrio);
    wait(&projector, "di nuovo due", showing);
    assert_eq!(fake.opened().len(), 2);

    // Spegnendone uno l'altro resta com'è.
    projector.show_on(tv_on("sala"));
    wait(&projector, "ne resta uno", |s| s.outputs.len() == 1);
    assert!(running(first.1) && !running(second.1));
    assert!(fake.awake());
}

#[test]
fn an_unplugged_screen_comes_back() {
    let (fake, projector) = start();
    projector.show_on(tv_on("sala"));
    wait_status(&projector, &Status::Showing);
    let sala = fake.0.lock().unwrap().screens.pop().unwrap();
    wait_status(&projector, &Status::Disconnected);
    wait(&projector, "uno schermo", |s| s.screens.len() == 1);
    fake.0.lock().unwrap().screens.push(sala);
    wait_status(&projector, &Status::Showing);
    // La finestra è sempre la stessa: si nasconde e torna da sola.
    assert_eq!(fake.opened().len(), 1);

    let process = fake.opened()[0].1;
    drop(projector);
    assert!(!running(process), "senza regia non resta aperta");
    assert!(!fake.awake());
}

#[test]
fn never_opens_over_the_control_window() {
    let (fake, projector) = start();
    projector.show_on(tv_on("regia"));
    wait_status(&projector, &Status::OnControlScreen);
    assert!(fake.opened().is_empty());
    // La regia si sposta sull'altro schermo: ora c'è posto.
    fake.0.lock().unwrap().screens = vec![screen("regia", 0, false), screen("sala", 1920, true)];
    wait_status(&projector, &Status::Showing);
    assert_eq!(fake.opened()[0].0, "regia");
}

#[test]
fn problems_are_reported_without_insisting() {
    let (fake, projector) = start();
    fake.0.lock().unwrap().refuses = true;
    projector.show_on(tv_on("sala"));
    wait_status(&projector, &Status::Failed("file mancante".into()));

    fake.0.lock().unwrap().refuses = false;
    fake.0.lock().unwrap().fragile = true;
    let failed = Status::Failed("la finestra del proiettore si chiude appena aperta".into());
    wait_status(&projector, &failed);
    let before = fake.opened().len();
    std::thread::sleep(Duration::from_secs(1));
    assert!(fake.opened().len() <= before + 2, "riprova con calma");

    fake.0.lock().unwrap().fragile = false;
    wait_status(&projector, &Status::Showing);
}
