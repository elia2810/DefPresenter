//! Gli indirizzi di questo PC e il firewall.

use std::net::{IpAddr, Ipv4Addr, UdpSocket};

/// Una scheda di rete collegata.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Network {
    /// Resta lo stesso anche se l'indirizzo cambia.
    pub id: String,
    /// "Wi-Fi", "Cavo di rete" oppure il nome dato da Windows.
    pub name: String,
    pub address: Ipv4Addr,
    /// Di un programma, come una VPN: i telefoni di solito non ci arrivano.
    pub is_virtual: bool,
}

/// Perché i telefoni non riescono a collegarsi.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Blocked {
    /// Windows considera pubblica la rete, e lì chiude quasi tutto.
    PublicNetwork,
    /// La rete va bene, ma manca il permesso per DefPresenter.
    Firewall,
}

/// L'indirizzo della scheda usata per uscire. Non manda nulla in rete.
fn way_out() -> Option<Ipv4Addr> {
    let socket = UdpSocket::bind((Ipv4Addr::UNSPECIFIED, 0)).ok()?;
    // Un indirizzo riservato agli esempi: basta per far scegliere la scheda.
    socket.connect((Ipv4Addr::new(192, 0, 2, 1), 9)).ok()?;
    match socket.local_addr().ok()?.ip() {
        IpAddr::V4(address) if !address.is_loopback() => Some(address),
        _ => None,
    }
}

/// Le reti da proporre, la migliore per prima.
pub fn networks() -> Vec<Network> {
    let mut networks = system::adapters();
    let best = way_out();
    networks.sort_by_key(|n| (Some(n.address) != best || n.is_virtual, n.is_virtual));
    networks
}

pub use system::blocked;

#[cfg(windows)]
#[allow(unsafe_code)]
mod system {
    use std::net::Ipv4Addr;

    use windows::Win32::Foundation::{ERROR_BUFFER_OVERFLOW, ERROR_SUCCESS};
    use windows::Win32::NetworkManagement::IpHelper::{
        GAA_FLAG_SKIP_ANYCAST, GAA_FLAG_SKIP_DNS_SERVER, GAA_FLAG_SKIP_MULTICAST,
        GetAdaptersAddresses, IP_ADAPTER_ADDRESSES_LH,
    };
    use windows::Win32::NetworkManagement::Ndis::IfOperStatusUp;
    use windows::Win32::NetworkManagement::WindowsFirewall::{
        INetFwMgr, NET_FW_IP_PROTOCOL_TCP, NET_FW_IP_VERSION_V4, NetFwMgr,
    };
    use windows::Win32::Networking::NetworkListManager::{
        INetworkListManager, NLM_ENUM_NETWORK_CONNECTED, NLM_NETWORK_CATEGORY_PUBLIC,
        NetworkListManager,
    };
    use windows::Win32::Networking::WinSock::{AF_INET, SOCKADDR_IN};
    use windows::Win32::System::Com::{
        CLSCTX_ALL, COINIT_MULTITHREADED, CoCreateInstance, CoInitializeEx, CoUninitialize,
    };
    use windows::Win32::System::Variant::VARIANT;
    use windows::core::{BSTR, PWSTR, Result};

    use super::{Blocked, Network};

    const ETHERNET: u32 = 6;
    const LOOPBACK: u32 = 24;
    const WIFI: u32 = 71;

    pub fn adapters() -> Vec<Network> {
        let flags = GAA_FLAG_SKIP_ANYCAST | GAA_FLAG_SKIP_MULTICAST | GAA_FLAG_SKIP_DNS_SERVER;
        let mut size = 16 * 1024;
        let mut found = Vec::new();
        for _ in 0..4 {
            // Di numeri a 64 bit, così è allineato come la struttura.
            let mut buffer = vec![0u64; (size as usize).div_ceil(8)];
            let first = buffer.as_mut_ptr().cast::<IP_ADAPTER_ADDRESSES_LH>();
            // SAFETY: `size` è la misura di `buffer`. Se non basta Windows la
            // corregge e si riprova.
            let result = unsafe {
                GetAdaptersAddresses(u32::from(AF_INET.0), flags, None, Some(first), &raw mut size)
            };
            if result == ERROR_BUFFER_OVERFLOW.0 {
                continue;
            }
            if result == ERROR_SUCCESS.0 {
                let mut next = first.cast_const();
                // SAFETY: Windows ha scritto un elenco che finisce con un
                // puntatore nullo, tutto dentro `buffer`.
                while let Some(adapter) = unsafe { next.as_ref() } {
                    found.extend(unsafe { read(adapter) });
                    next = adapter.Next;
                }
            }
            break;
        }
        found
    }

    /// # Safety
    ///
    /// `adapter` deve venire da `GetAdaptersAddresses`, con il buffer ancora
    /// vivo.
    unsafe fn read(adapter: &IP_ADAPTER_ADDRESSES_LH) -> Option<Network> {
        if adapter.OperStatus != IfOperStatusUp || adapter.IfType == LOOPBACK {
            return None;
        }
        // SAFETY: con AF_INET gli indirizzi sono tutti IPv4; i testi finiscono
        // con uno zero.
        let (address, id, given, description) = unsafe {
            let unicast = adapter.FirstUnicastAddress.as_ref()?;
            let socket = unicast.Address.lpSockaddr.cast::<SOCKADDR_IN>().as_ref()?;
            (
                Ipv4Addr::from(socket.sin_addr.S_un.S_addr.to_ne_bytes()),
                adapter.AdapterName.to_string().ok()?,
                text(adapter.FriendlyName),
                text(adapter.Description),
            )
        };
        // 169.254: la scheda non ha avuto un indirizzo dalla rete.
        if address.is_link_local() || address.is_unspecified() {
            return None;
        }
        let traces = ["virtual", "hyper-v", "vpn", "tap-", "vmware", "wsl", "bluetooth"];
        let description = description.to_lowercase();
        let is_virtual = !matches!(adapter.IfType, ETHERNET | WIFI)
            || traces.iter().any(|t| description.contains(t));
        let name = match adapter.IfType {
            _ if is_virtual => given,
            WIFI => "Wi-Fi".to_owned(),
            _ => "Cavo di rete".to_owned(),
        };
        Some(Network { id, name, address, is_virtual })
    }

    unsafe fn text(value: PWSTR) -> String {
        // SAFETY: lo garantisce chi chiama.
        unsafe { value.to_string() }.unwrap_or_default()
    }

    /// Dice se Windows chiude questa porta agli altri dispositivi. Se non si
    /// riesce a saperlo risponde di no: un avviso sbagliato confonde.
    pub fn blocked(port: u16) -> Option<Blocked> {
        // SAFETY: COM si chiude solo dopo aver lasciato tutti gli oggetti, che
        // vivono dentro `ask`.
        unsafe {
            if CoInitializeEx(None, COINIT_MULTITHREADED).is_err() {
                return None;
            }
            let answer = ask(port);
            CoUninitialize();
            answer.ok().flatten()
        }
    }

    unsafe fn ask(port: u16) -> Result<Option<Blocked>> {
        let program = std::env::current_exe().unwrap_or_default();
        let program = BSTR::from(program.to_string_lossy().as_ref());
        let (mut allowed, mut restricted) = (VARIANT::default(), VARIANT::default());
        // SAFETY: COM è aperto e i puntatori sono a variabili di questa
        // funzione.
        unsafe {
            let firewall: INetFwMgr = CoCreateInstance(&NetFwMgr, None, CLSCTX_ALL)?;
            firewall.IsPortAllowed(
                &program,
                NET_FW_IP_VERSION_V4,
                i32::from(port),
                &BSTR::new(),
                NET_FW_IP_PROTOCOL_TCP,
                &raw mut allowed,
                &raw mut restricted,
            )?;
            if bool::try_from(&allowed)? {
                return Ok(None);
            }
            let manager: INetworkListManager =
                CoCreateInstance(&NetworkListManager, None, CLSCTX_ALL)?;
            let networks = manager.GetNetworks(NLM_ENUM_NETWORK_CONNECTED)?;
            loop {
                let mut found = [None];
                let mut count = 0;
                networks.Next(&mut found, Some(&raw mut count))?;
                let [Some(network)] = found else { break };
                if network.GetCategory()? == NLM_NETWORK_CATEGORY_PUBLIC {
                    return Ok(Some(Blocked::PublicNetwork));
                }
            }
        }
        Ok(Some(Blocked::Firewall))
    }
}

/// Per gli altri sistemi, finché non servono davvero.
#[cfg(not(windows))]
mod system {
    use super::{Blocked, Network, way_out};

    pub fn adapters() -> Vec<Network> {
        way_out()
            .map(|address| Network {
                id: "rete".into(),
                name: "Rete".into(),
                address,
                is_virtual: false,
            })
            .into_iter()
            .collect()
    }

    pub fn blocked(_port: u16) -> Option<Blocked> {
        None
    }
}
