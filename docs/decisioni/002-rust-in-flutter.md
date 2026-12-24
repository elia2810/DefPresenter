# 002. Rust in Flutter: flutter_rust_bridge con Native Assets

**Data:** 24/12/2026. **Stato:** decisa.

## Scelta

`flutter_rust_bridge` 2.13.0, compilato con i **Native Assets** di Flutter (`flutter_rust_bridge_hooks`).
Il crate del ponte resta in `rust/bridge`, come nel piano.

## Misure

Build release su Windows.

| Prova | Risultato |
|---|---|
| Avvio del motore Rust | 2 ms |
| Funzione sincrona | 0,45 µs a chiamata, su 100.000 chiamate |
| Flusso di eventi | 200 su 200 arrivati. Ritardo sotto 0,1 ms nel 95% dei casi, massimo 3,7 ms |
| Dimensione della DLL, con server e mDNS | 2,7 MB |
| Crate fuori dall'app, in un workspace Cargo | Compila e funziona |

## Perché non Cargokit

È il metodo predefinito del generatore, ma nella 2.13.0 la creazione del progetto si blocca su Windows con un errore
interno (`unexpected file extension`), due volte su due. I Native Assets sono anche il meccanismo ufficiale di Flutter
e non aggiungono un plugin intermedio.

## Come va fatta

- `apps/desktop/hook/build.dart` indica il crate con `cratePath: '../../rust/bridge'`.
- Il crate deve avere `crate-type = ["cdylib", "staticlib"]`.
- **`rust/bridge` vuole una sua `rust-toolchain.toml`**, con versione esatta e `targets = ["x86_64-pc-windows-msvc"]`.
  Quella nella radice non basta: le due versioni vanno tenute uguali.
- Il codice generato si salva nel repo. Per rigenerarlo servono `flutter_rust_bridge_codegen` 2.13.0 e `cargo-expand`.
- Il lint `unsafe_code = "deny"` del workspace va escluso per il ponte, perché il codice generato lo usa.
- La build Windows nella CI ora compila anche Rust: serve la cache di Cargo.
