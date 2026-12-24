# Prove della fase 1

Codice da buttare: serve a scegliere, non a costruire. Questo branch non si unisce a `main`.
Le conclusioni sono in `docs/decisioni/` su `main`.

- `prova_pc/`: app Windows con Rust dentro. `--auto` apre il proiettore, `--lan` apre il server alla rete.
- `motore/`: server WebSocket, mDNS, monitor e processo del proiettore.
- `prova_telefono/`: app Android per mDNS, IP e permesso di rete locale.
- `misure/`: script usati per misurare. I percorsi sono quelli del PC di sviluppo.
