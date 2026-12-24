use crate::frb_generated::StreamSink;
use crate::{monitor, server};
use flutter_rust_bridge::frb;
use std::time::{SystemTime, UNIX_EPOCH};

pub struct MonitorInfo {
    pub id: String,
    pub device: String,
    pub x: i32,
    pub y: i32,
    pub width: i32,
    pub height: i32,
    pub scale: u32,
    pub primary: bool,
}

pub struct LiveState {
    pub rev: u64,
    pub index: u32,
    pub black: bool,
    pub label: String,
    pub text: String,
    pub clients: u32,
}

#[frb(init)]
pub fn init_app() {
    flutter_rust_bridge::setup_default_user_utils();
}

#[frb(sync)]
pub fn add(a: i32, b: i32) -> i32 {
    a + b
}

fn now_us() -> i64 {
    SystemTime::now().duration_since(UNIX_EPOCH).unwrap().as_micros() as i64
}

/// Manda `count` orari, uno ogni `every_ms`, per misurare il ritardo del flusso.
pub fn beats(count: u32, every_ms: u64, sink: StreamSink<i64>) {
    for _ in 0..count {
        let _ = sink.add(now_us());
        std::thread::sleep(std::time::Duration::from_millis(every_ms));
    }
}

fn live() -> LiveState {
    let s = server::ENGINE.state.lock().unwrap();
    let (label, text) = server::SLIDES[s.index];
    LiveState {
        rev: s.rev,
        index: s.index as u32,
        black: s.black,
        label: label.into(),
        text: text.into(),
        clients: s.clients.len() as u32,
    }
}

pub fn states(sink: StreamSink<LiveState>) {
    let mut rx = server::ENGINE.tx.subscribe();
    let _ = sink.add(live());
    while rx.blocking_recv().is_ok() {
        if sink.add(live()).is_err() {
            break;
        }
    }
}

#[frb(sync)]
pub fn monitors() -> Vec<MonitorInfo> {
    monitor::list()
        .into_iter()
        .map(|m| MonitorInfo {
            id: m.id,
            device: m.device,
            x: m.x,
            y: m.y,
            width: m.width,
            height: m.height,
            scale: m.scale,
            primary: m.primary,
        })
        .collect()
}

pub fn start_server(lan: bool) -> Result<u16, String> {
    server::start(lan)
}

#[frb(sync)]
pub fn command(action: String) -> bool {
    server::command(&action, None).is_ok()
}

#[frb(sync)]
pub fn best_ip() -> String {
    server::best_ip().map(|i| i.to_string()).unwrap_or_default()
}

pub fn open_projector(exe: String, monitor: String, port: u16) -> Result<u32, String> {
    monitor::spawn_projector(&exe, &monitor, port).map(|c| c.id())
}
