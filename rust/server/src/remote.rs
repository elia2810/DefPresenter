//! La parte aperta alla rete locale: si accende e si spegne dalle
//! impostazioni.

use std::net::{Ipv4Addr, SocketAddr};
use std::sync::Arc;
use std::time::Duration;

use mdns_sd::{ServiceDaemon, ServiceInfo};
use tokio::net::TcpListener;
use tokio::sync::watch;
use tokio::task::{JoinHandle, spawn_blocking};

use crate::hub::Hub;
use crate::network::{Network, blocked, networks};
use crate::pairing::{self, Qr};
use crate::web::Web;
use crate::{Latest, Options, router};

/// Il nome con cui i telefoni cercano i PC.
const SERVICE: &str = "_defpresenter._tcp.local.";
/// Ogni quanto si guarda se rete e firewall sono cambiati.
const CHECK_EVERY: Duration = Duration::from_secs(3);
/// Quante porte si provano, a partire dalla prima.
const ATTEMPTS: u16 = 20;

/// Cosa vuole l'utente.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct Wanted {
    pub enabled: bool,
    /// La rete scelta a mano. Se manca o non c'è più vale la migliore.
    pub network: Option<String>,
    /// Cambia per ricontrollare subito.
    pub check: u32,
}

/// Il server in ascolto. Eliminandolo smette di accettare telefoni.
struct Listening {
    port: u16,
    task: JoinHandle<()>,
}

impl Drop for Listening {
    fn drop(&mut self) {
        self.task.abort();
    }
}

pub async fn run(
    hub: Arc<Hub>,
    latest: Latest,
    web: Arc<Web>,
    mut wanted: watch::Receiver<Wanted>,
    options: Options,
) {
    let mut listening: Option<Listening> = None;
    let mut announcement: Option<Announcement> = None;
    loop {
        let now = wanted.borrow_and_update().clone();
        if now.enabled {
            if listening.as_ref().is_none_or(|l| l.task.is_finished()) {
                listening = listen(&hub, &latest, &web, &options).await;
            }
            let port = listening.as_ref().map(|l| l.port);
            let found = spawn_blocking(move || (networks(), port.and_then(blocked)));
            let (networks, blocked) = found.await.unwrap_or_default();
            let chosen = choose(&networks, now.network.as_deref()).cloned();

            if options.announce
                && let Some(port) = port
            {
                let addresses = reachable(&networks);
                if announcement.as_ref().is_none_or(|a| !a.is_for(port, &addresses)) {
                    // Prima si toglie il vecchio, che ha lo stesso nome.
                    drop(announcement.take());
                    announcement = Announcement::new(&hub, port, addresses);
                }
            }
            let address = chosen.as_ref().map(|n| n.address);
            let qr =
                address.zip(port).and_then(|(a, p)| Qr::new(&pairing::link(a, p, &hub.server_id)));
            hub.update(|remote| {
                remote.enabled = true;
                remote.networks = networks;
                remote.network = chosen.map(|n| n.id);
                remote.address = address;
                remote.port = port;
                remote.qr = qr;
                remote.blocked = blocked;
                remote.problem = port.is_none().then(|| "Nessuna porta libera".to_owned());
            });
        } else {
            listening = None;
            announcement = None;
            hub.close_all();
            hub.update(|remote| {
                *remote = crate::RemoteState { code: remote.code.clone(), ..Default::default() };
            });
        }
        let changed = if now.enabled {
            tokio::select! {
                changed = wanted.changed() => changed,
                () = tokio::time::sleep(CHECK_EVERY) => Ok(()),
            }
        } else {
            wanted.changed().await
        };
        if changed.is_err() {
            break;
        }
    }
}

async fn listen(
    hub: &Arc<Hub>,
    latest: &Latest,
    web: &Arc<Web>,
    options: &Options,
) -> Option<Listening> {
    for port in options.first_port..options.first_port.saturating_add(ATTEMPTS) {
        let Ok(listener) = TcpListener::bind((options.address, port)).await else { continue };
        let Ok(address) = listener.local_addr() else { continue };
        let service = router::network(hub.clone(), latest.clone())
            // Così OBS può stare anche su un altro PC.
            .merge(router::pages(web.clone()))
            .into_make_service_with_connect_info::<SocketAddr>();
        let task = tokio::spawn(async move {
            let _ = axum::serve(listener, service).await;
        });
        return Some(Listening { port: address.port(), task });
    }
    None
}

fn choose<'a>(networks: &'a [Network], wanted: Option<&str>) -> Option<&'a Network> {
    networks.iter().find(|n| Some(n.id.as_str()) == wanted).or(networks.first())
}

/// Gli indirizzi da annunciare. Quelli delle VPN farebbero solo perdere tempo,
/// a meno che non ci sia altro.
fn reachable(networks: &[Network]) -> Vec<Ipv4Addr> {
    let real: Vec<_> = networks.iter().filter(|n| !n.is_virtual).map(|n| n.address).collect();
    if real.is_empty() { networks.iter().map(|n| n.address).collect() } else { real }
}

/// L'annuncio mDNS, con cui i telefoni trovano il PC senza QR.
struct Announcement {
    daemon: ServiceDaemon,
    port: u16,
    addresses: Vec<Ipv4Addr>,
}

impl Announcement {
    fn new(hub: &Hub, port: u16, addresses: Vec<Ipv4Addr>) -> Option<Self> {
        let host = format!("defpresenter-{}.local.", hub.server_id);
        let list = addresses.iter().map(ToString::to_string).collect::<Vec<_>>().join(",");
        let properties = [("v", "1"), ("id", hub.server_id.as_str())];
        let service =
            ServiceInfo::new(SERVICE, &hub.name, &host, list.as_str(), port, &properties[..]);
        // Senza annuncio restano il QR e l'indirizzo scritto a mano.
        let daemon = ServiceDaemon::new().ok()?;
        daemon.register(service.ok()?).ok()?;
        Some(Self { daemon, port, addresses })
    }

    fn is_for(&self, port: u16, addresses: &[Ipv4Addr]) -> bool {
        self.port == port && self.addresses == addresses
    }
}

impl Drop for Announcement {
    fn drop(&mut self) {
        // Avvisa i telefoni che il PC non c'è più.
        let _ = self.daemon.shutdown();
    }
}
