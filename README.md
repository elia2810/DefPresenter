# DefPresenter

App Windows per proiettare canti e Bibbia in chiesa, con un'app Android che si collega al PC in rete locale.

**Stato:** fase 8 finita. L'app Windows importa canti e Bibbie, permette di scriverli e li proietta sullo schermo scelto. L'app Android si collega al PC per seguire le parole o per comandare la proiezione. Manca l'installer, che arriva con la fase 9.

L'app parte senza canti e senza Bibbie: ognuno importa i propri.

## Per iniziare

Servono:

- Flutter **3.50.4** (la versione è fissata in `pubspec.yaml`)
- Rust **1.100.0** con toolchain MSVC (fissata in `rust-toolchain.toml`)
- Visual Studio con "Sviluppo di applicazioni desktop con C++"
- Android SDK con NDK 28.2.13676358

```
flutter pub get
cd apps/desktop
flutter run -d windows
```

## Cartelle

| Cartella | Contenuto |
|---|---|
| `apps/desktop` | App Windows |
| `apps/remote` | App Android |
| `packages/presenter_ui` | Tema, animazioni e componenti condivisi |
| `packages/presenter_protocol` | Messaggi e client per il collegamento |
| `rust/` | Motore: dati, importazione, server, ponte con Flutter |
| `docs/mockup` | Sorgenti e anteprime del mockup |
| `docs/decisioni` | Scelte tecniche, una pagina ciascuna |

Per vedere tutti i componenti: `flutter run -d windows -t lib/main_gallery.dart` dentro `apps/desktop`.

Il piano completo è in [PIANO.md](PIANO.md).
