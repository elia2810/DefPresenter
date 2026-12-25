//! Server WebSocket: manda lo stato in proiezione a chi si collega ed esegue i
//! comandi di chi ha il permesso.
//!
//! Le porte sono due. Una, solo su questo PC, serve alla finestra del
//! proiettore ed è sempre aperta. L'altra, sulla rete locale, serve ai telefoni
//! e si apre solo se l'utente lo vuole. I messaggi sono descritti in
//! `docs/protocollo.md`.

mod client;
mod hub;
mod media;
mod network;
mod pairing;
pub mod protocol;
mod remote;
mod requests;
mod router;

use std::net::Ipv4Addr;
use std::sync::Arc;
use std::sync::mpsc::Receiver;
use std::time::Duration;

use presenter_core::Engine;
use tokio::net::TcpListener;
use tokio::runtime::Runtime;
use tokio::sync::watch;
use tokio::task::spawn_blocking;

pub use hub::{RemoteDevice, RemoteState};
pub use network::{Blocked, Network, networks};
pub use pairing::Qr;

use hub::Hub;
use protocol::StateMessage;
use remote::Wanted;

/// La prima porta da provare. Se è occupata si passa alle successive.
pub const DEFAULT_PORT: u16 = 47470;
/// Ogni quanto si guarda se la libreria è cambiata.
const LIBRARY_EVERY: Duration = Duration::from_millis(700);

/// L'ultimo stato. Chi è lento salta quelli vecchi: ogni messaggio è completo.
type Latest = watch::Receiver<Arc<StateMessage>>;

#[derive(Debug, thiserror::Error)]
pub enum Error {
    #[error("il server non parte: {0}")]
    Io(#[from] std::io::Error),
    #[error(transparent)]
    Library(#[from] presenter_core::Error),
}

/// Cambia solo nei test, che non devono aprirsi alla rete.
#[derive(Debug, Clone)]
pub struct Options {
    /// Su quali schede ascoltare i telefoni.
    pub address: Ipv4Addr,
    pub first_port: u16,
    /// Farsi trovare con mDNS.
    pub announce: bool,
    /// Il nome che vedono i telefoni.
    pub name: String,
}

impl Default for Options {
    fn default() -> Self {
        Self {
            address: Ipv4Addr::UNSPECIFIED,
            first_port: DEFAULT_PORT,
            announce: true,
            name: std::env::var("COMPUTERNAME").unwrap_or_else(|_| "PC".into()),
        }
    }
}

/// Dice ai telefoni che cercano nella libreria quando è cambiata. Chi scrive
/// può essere anche un'importazione, che usa un collegamento suo: guardare il
/// segno lasciato da SQLite vale per tutti.
async fn watch_library(hub: Arc<Hub>) {
    let mut last = None;
    loop {
        tokio::time::sleep(LIBRARY_EVERY).await;
        if !hub.has_controllers() {
            last = None;
            continue;
        }
        let engine = hub.engine.clone();
        let mark = spawn_blocking(move || engine.library().change_mark().ok()).await;
        let mark = mark.unwrap_or_default();
        if last.is_some() && mark != last {
            hub.library_changed();
        }
        last = mark;
    }
}

/// Il server. Si ferma quando viene eliminato.
pub struct Server {
    hub: Arc<Hub>,
    projector_port: u16,
    wanted: watch::Sender<Wanted>,
    // Eliminandolo si chiudono tutti i collegamenti.
    _runtime: Runtime,
}

impl Server {
    pub fn start(engine: Arc<Engine>, options: Options) -> Result<Self, Error> {
        let runtime = tokio::runtime::Builder::new_multi_thread()
            .worker_threads(2)
            .thread_name("server")
            .enable_all()
            .build()?;

        let updates = engine.subscribe();
        let (sender, latest) = watch::channel(Arc::new((&*engine.state()).into()));
        std::thread::Builder::new().name("stato".into()).spawn(move || {
            // Finisce quando non c'è più il motore o il server.
            for state in updates {
                if sender.send(Arc::new((&*state).into())).is_err() {
                    break;
                }
            }
        })?;

        let hub = Arc::new(Hub::new(engine, options.name.clone())?);
        // Una porta qualsiasi: la regia la dice al proiettore quando lo apre.
        let listener = runtime.block_on(TcpListener::bind((Ipv4Addr::LOCALHOST, 0)))?;
        let projector_port = listener.local_addr()?.port();
        let projector = router::projector(hub.clone(), latest.clone());
        runtime.spawn(async move { axum::serve(listener, projector).await });

        runtime.spawn(watch_library(hub.clone()));
        let (wanted, wishes) = watch::channel(Wanted::default());
        runtime.spawn(remote::run(hub.clone(), latest, wishes, options));
        Ok(Self { hub, projector_port, wanted, _runtime: runtime })
    }

    /// La porta per la finestra del proiettore, solo su questo PC.
    pub fn projector_port(&self) -> u16 {
        self.projector_port
    }

    /// Accetta i telefoni sulla rete locale, oppure li scollega tutti.
    /// `network` è la scheda da mettere nel QR, se scelta a mano.
    pub fn set_remote(&self, enabled: bool, network: Option<String>) {
        self.wanted.send_modify(|w| {
            w.enabled = enabled;
            w.network = network;
        });
    }

    /// Ricontrolla subito rete e firewall.
    pub fn check_again(&self) {
        self.wanted.send_modify(|w| w.check = w.check.wrapping_add(1));
    }

    /// Riceve subito lo stato del collegamento, poi ogni cambio.
    pub fn subscribe(&self) -> Receiver<RemoteState> {
        self.hub.subscribe()
    }

    /// Un altro codice. Chi ha già il permesso lo conserva.
    pub fn new_code(&self) {
        self.hub.update(|remote| remote.code = pairing::new_code());
    }

    /// Dà o toglie a un telefono il permesso di comandare.
    pub fn set_permission(&self, device: &str, can_command: bool) -> Result<(), Error> {
        Ok(self.hub.set_permission(device, can_command)?)
    }

    /// Scollega un telefono. Per comandare di nuovo gli servirà il codice.
    pub fn remove_device(&self, device: &str) -> Result<(), Error> {
        Ok(self.hub.remove(device)?)
    }
}
