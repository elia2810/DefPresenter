//! Cerca per tre secondi i PC con DefPresenter in rete, come fa un telefono.

use std::time::{Duration, Instant};

use mdns_sd::{ServiceDaemon, ServiceEvent};

fn main() -> Result<(), mdns_sd::Error> {
    let daemon = ServiceDaemon::new()?;
    let found = daemon.browse("_defpresenter._tcp.local.")?;
    let start = Instant::now();
    while let Some(left) = Duration::from_secs(3).checked_sub(start.elapsed()) {
        if let Ok(ServiceEvent::ServiceResolved(service)) = found.recv_timeout(left) {
            println!("dopo {:?}: {service:?}", start.elapsed());
        }
    }
    daemon.shutdown()?;
    Ok(())
}
