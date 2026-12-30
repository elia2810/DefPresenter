//! Chi è collegato e cosa può fare. I permessi si decidono solo qui.

use std::collections::BTreeMap;
use std::net::{IpAddr, Ipv4Addr};
use std::sync::mpsc::{Receiver, Sender, channel};
use std::sync::{Arc, Mutex, MutexGuard, PoisonError};
use std::time::Instant;

use presenter_core::{Device, Engine};
use tokio::sync::mpsc::UnboundedSender;

use crate::network::{Blocked, Network};
use crate::pairing::{self, Attempts, Qr};
use crate::protocol::{ErrorCode, Hello, Role, ServerMessage};

/// Oltre, un PC normale resta comunque tranquillo, ma qualcosa non va.
const MOST_CLIENTS: usize = 200;
const LONGEST_NAME: usize = 60;
const LONGEST_ID: usize = 100;

/// Il collegamento dei telefoni, visto dalle impostazioni del PC.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct RemoteState {
    /// Con `false` nessuno si collega, nemmeno per leggere.
    pub enabled: bool,
    /// Il codice a sei cifre per comandare.
    pub code: String,
    pub networks: Vec<Network>,
    /// La rete nel QR, tra quelle in `networks`.
    pub network: Option<String>,
    /// L'indirizzo nel QR.
    pub address: Option<Ipv4Addr>,
    /// La porta su cui si ascolta davvero.
    pub port: Option<u16>,
    pub qr: Option<Qr>,
    /// Perché il server non parte.
    pub problem: Option<String>,
    /// Il server c'è, ma Windows non lascia passare i telefoni.
    pub blocked: Option<Blocked>,
    /// Prima chi è collegato.
    pub devices: Vec<RemoteDevice>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RemoteDevice {
    pub id: String,
    pub name: String,
    pub tablet: bool,
    pub can_command: bool,
    /// Chi può comandare resta in elenco anche quando non è collegato.
    pub connected: bool,
    /// Adesso fa vedere le slide a tutto schermo.
    pub mirroring: bool,
}

/// Cosa mandare a un client oltre allo stato.
pub enum Outgoing {
    Message(Box<ServerMessage>),
    /// Spiega perché, poi chiude.
    Refuse(ErrorCode),
    /// Chiude e basta: il telefono riproverà da solo.
    Close,
}

pub struct Joined {
    pub seat: u64,
    pub role: Role,
    /// Da salvare, se un telefono autorizzato ha cambiato nome.
    pub new_name: Option<String>,
}

struct Client {
    device_id: String,
    name: String,
    kind: &'static str,
    controller: bool,
    mirroring: bool,
    address: IpAddr,
    outgoing: UnboundedSender<Outgoing>,
}

pub struct Hub {
    pub engine: Arc<Engine>,
    pub server_id: String,
    pub name: String,
    inner: Mutex<Inner>,
}

struct Inner {
    clients: BTreeMap<u64, Client>,
    next: u64,
    /// I telefoni che possono comandare, come nel database.
    known: Vec<Device>,
    attempts: Attempts,
    /// Senza i dispositivi: quelli si aggiungono quando si pubblica.
    remote: RemoteState,
    published: RemoteState,
    listeners: Vec<Sender<RemoteState>>,
}

impl Hub {
    pub fn new(engine: Arc<Engine>, name: String) -> presenter_core::Result<Self> {
        let (server_id, known) = {
            let mut library = engine.library();
            (library.server_id(pairing::new_server_id)?, library.devices()?)
        };
        let remote = RemoteState { code: pairing::new_code(), ..Default::default() };
        let inner = Inner {
            clients: BTreeMap::new(),
            next: 0,
            known,
            attempts: Attempts::default(),
            remote,
            published: RemoteState::default(),
            listeners: Vec::new(),
        };
        let hub = Self { engine, server_id, name, inner: Mutex::new(inner) };
        hub.lock().publish();
        Ok(hub)
    }

    fn lock(&self) -> MutexGuard<'_, Inner> {
        self.inner.lock().unwrap_or_else(PoisonError::into_inner)
    }

    /// Riceve subito lo stato attuale, poi ogni cambio.
    pub fn subscribe(&self) -> Receiver<RemoteState> {
        let (sender, receiver) = channel();
        let mut inner = self.lock();
        let _ = sender.send(inner.published.clone());
        inner.listeners.push(sender);
        receiver
    }

    /// Cambia rete, porta e avvisi.
    pub fn update(&self, change: impl FnOnce(&mut RemoteState)) {
        let mut inner = self.lock();
        change(&mut inner.remote);
        inner.publish();
    }

    /// Un telefono si presenta. Il `device_id` serve solo a riconoscerlo: per
    /// comandare ci vuole il token.
    pub fn join(
        &self,
        hello: &Hello,
        address: IpAddr,
        outgoing: UnboundedSender<Outgoing>,
    ) -> Result<Joined, ErrorCode> {
        if hello.device_id.is_empty() || hello.device_id.len() > LONGEST_ID {
            return Err(ErrorCode::HelloExpected);
        }
        let kind = if hello.form == "tablet" { "tablet" } else { "phone" };
        let name = clean_name(&hello.name, kind);

        let mut inner = self.lock();
        let hash = hello.token.as_deref().map(pairing::fingerprint);
        let known = inner.known.iter_mut().find(|d| {
            d.id == hello.device_id
                && hash.as_deref().is_some_and(|h| pairing::same(h, &d.token_hash))
        });
        let controller = known.is_some();
        let renamed = known.is_some_and(|d| {
            let changed = d.name != name;
            d.name.clone_from(&name);
            changed
        });

        // Lo stesso telefono che torna prende il posto del collegamento
        // vecchio. Chi non ha il token non può però scacciare chi ce l'ha.
        inner.clients.retain(|_, c| {
            let replaced = c.device_id == hello.device_id && (controller || !c.controller);
            if replaced {
                let _ = c.outgoing.send(Outgoing::Close);
            }
            !replaced
        });
        if inner.clients.len() >= MOST_CLIENTS {
            return Err(ErrorCode::Full);
        }
        inner.next += 1;
        let seat = inner.next;
        let client = Client {
            device_id: hello.device_id.clone(),
            name: name.clone(),
            kind,
            controller,
            mirroring: false,
            address,
            outgoing,
        };
        inner.clients.insert(seat, client);
        inner.publish();
        let role = if controller { Role::Controller } else { Role::Viewer };
        Ok(Joined { seat, role, new_name: renamed.then_some(name) })
    }

    pub fn leave(&self, seat: u64) {
        let mut inner = self.lock();
        if inner.clients.remove(&seat).is_some() {
            inner.publish();
        }
    }

    pub fn set_mirroring(&self, seat: u64, on: bool) {
        let mut inner = self.lock();
        if let Some(client) = inner.clients.get_mut(&seat) {
            client.mirroring = on;
            inner.publish();
        }
    }

    pub fn can_command(&self, seat: u64) -> bool {
        self.lock().clients.get(&seat).is_some_and(|c| c.controller)
    }

    /// Dà il permesso a chi scrive il codice giusto. Restituisce il token, o
    /// perché no e quanti tentativi restano.
    pub fn claim(&self, seat: u64, code: &str) -> Result<String, (ErrorCode, usize)> {
        let device = {
            let mut inner = self.lock();
            let client = inner.clients.get(&seat).ok_or((ErrorCode::Forbidden, 0))?;
            let names = [format!("d {}", client.device_id), format!("i {}", client.address)];
            let device = client.device();
            if inner.attempts.left(&names, Instant::now()) == 0 {
                return Err((ErrorCode::TooManyAttempts, 0));
            }
            // Il codice si legge a gruppi di tre: "482 913".
            let digits: String = code.chars().filter(|c| !c.is_whitespace()).collect();
            if !pairing::same(&digits, &inner.remote.code) {
                let now = Instant::now();
                inner.attempts.wrong(&names, now);
                return Err((ErrorCode::WrongCode, inner.attempts.left(&names, now)));
            }
            device
        };
        self.authorize(device).map_err(|_| (ErrorCode::Internal, Attempts::MOST))
    }

    /// Dà o toglie il permesso dal PC.
    pub fn set_permission(&self, id: &str, can_command: bool) -> presenter_core::Result<()> {
        if can_command {
            let device = {
                let inner = self.lock();
                inner.clients.values().find(|c| c.device_id == id).map(Client::device)
            };
            // Il token si può dare solo a chi è collegato.
            let device = device.ok_or(presenter_core::Error::NotFound)?;
            let token = self.authorize(device)?;
            self.tell(id, true, || {
                let token = Some(token.clone());
                Outgoing::Message(Box::new(ServerMessage::Role { role: Role::Controller, token }))
            });
        } else {
            self.forget(id)?;
            self.tell(id, false, || {
                Outgoing::Message(Box::new(ServerMessage::Role { role: Role::Viewer, token: None }))
            });
        }
        Ok(())
    }

    /// Scollega un telefono e annulla il suo token.
    pub fn remove(&self, id: &str) -> presenter_core::Result<()> {
        self.forget(id)?;
        self.tell(id, false, || Outgoing::Refuse(ErrorCode::Removed));
        Ok(())
    }

    /// Vero se c'è qualcuno a cui interessa se la libreria cambia.
    pub fn has_controllers(&self) -> bool {
        self.lock().clients.values().any(|c| c.controller)
    }

    pub fn library_changed(&self) {
        for client in self.lock().clients.values().filter(|c| c.controller) {
            let _ =
                client.outgoing.send(Outgoing::Message(Box::new(ServerMessage::LibraryChanged)));
        }
    }

    pub fn close_all(&self) {
        for client in self.lock().clients.values() {
            let _ = client.outgoing.send(Outgoing::Close);
        }
    }

    /// Salva il permesso con un token nuovo.
    fn authorize(&self, mut device: Device) -> presenter_core::Result<String> {
        let token = pairing::new_token();
        device.token_hash = pairing::fingerprint(&token);
        self.engine.library().authorize_device(&device)?;
        let mut inner = self.lock();
        for client in inner.clients.values_mut().filter(|c| c.device_id == device.id) {
            client.controller = true;
        }
        inner.known.retain(|d| d.id != device.id);
        inner.known.push(device);
        inner.publish();
        Ok(token)
    }

    /// Dal prossimo messaggio in poi il permesso non c'è più.
    fn forget(&self, id: &str) -> presenter_core::Result<()> {
        // Prima si blocca, poi si salva: se il disco non va, il telefono non
        // deve continuare a comandare.
        {
            let mut inner = self.lock();
            inner.known.retain(|d| d.id != id);
            for client in inner.clients.values_mut().filter(|c| c.device_id == id) {
                client.controller = false;
            }
            inner.publish();
        }
        self.engine.library().forget_device(id)
    }

    fn tell(&self, id: &str, controllers_only: bool, message: impl Fn() -> Outgoing) {
        let inner = self.lock();
        for client in inner.clients.values().filter(|c| c.device_id == id) {
            if client.controller || !controllers_only {
                let _ = client.outgoing.send(message());
            }
        }
    }
}

impl Client {
    fn device(&self) -> Device {
        Device {
            id: self.device_id.clone(),
            name: self.name.clone(),
            kind: self.kind.into(),
            token_hash: String::new(),
        }
    }
}

impl Inner {
    fn publish(&mut self) {
        let mut state = self.remote.clone();
        state.devices = self.devices();
        if state != self.published {
            self.listeners.retain(|l| l.send(state.clone()).is_ok());
            self.published = state;
        }
    }

    fn devices(&self) -> Vec<RemoteDevice> {
        let mut devices: Vec<RemoteDevice> = Vec::new();
        for client in self.clients.values() {
            match devices.iter_mut().find(|d| d.id == client.device_id) {
                Some(same) => {
                    same.can_command |= client.controller;
                    same.mirroring |= client.mirroring;
                }
                None => devices.push(RemoteDevice {
                    id: client.device_id.clone(),
                    name: client.name.clone(),
                    tablet: client.kind == "tablet",
                    can_command: client.controller,
                    connected: true,
                    mirroring: client.mirroring,
                }),
            }
        }
        for device in &self.known {
            if !devices.iter().any(|d| d.id == device.id) {
                devices.push(RemoteDevice {
                    id: device.id.clone(),
                    name: device.name.clone(),
                    tablet: device.kind == "tablet",
                    can_command: true,
                    connected: false,
                    mirroring: false,
                });
            }
        }
        devices.sort_by_key(|d| (!d.connected, d.name.to_lowercase(), d.id.clone()));
        devices
    }
}

/// Il nome lo sceglie il telefono, quindi può contenere qualsiasi cosa.
fn clean_name(name: &str, kind: &str) -> String {
    let words: Vec<&str> = name
        .split(|c: char| c.is_whitespace() || c.is_control())
        .filter(|w| !w.is_empty())
        .collect();
    let name: String = words.join(" ").chars().take(LONGEST_NAME).collect();
    match (name.is_empty(), kind) {
        (false, _) => name,
        (true, "tablet") => "Tablet".into(),
        (true, _) => "Telefono".into(),
    }
}
