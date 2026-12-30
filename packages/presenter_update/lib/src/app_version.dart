/// La versione di questa app. Un test controlla che sia la stessa dei
/// `pubspec.yaml` delle due app: si alzano insieme, vedi `docs/rilascio.md`.
const appVersion = '0.4.0-beta.2';

/// Vero se [version] viene dopo [than]. Una beta, come "1.2.3-beta.1", viene
/// prima della sua versione definitiva. Ciò che non si capisce non è mai più
/// nuovo.
bool isNewer(String version, {required String than}) {
  final (a, b) = (_parts(version), _parts(than));
  if (a == null || b == null) return false;
  for (var i = 0; i < 4; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}

const _finished = 1 << 30;

/// Una beta si dà a chi vuole provarla: l'app non la propone mai da sola.
bool isBeta(String version) => version.contains('-');

List<int>? _parts(String version) {
  final match = RegExp(r'^(\d+)\.(\d+)\.(\d+)(?:-beta\.(\d+))?$')
      .firstMatch(version);
  if (match == null) return null;
  return [
    for (var i = 1; i <= 3; i++) int.parse(match[i]!),
    // La definitiva viene dopo ogni sua beta.
    match[4] == null ? _finished : int.parse(match[4]!),
  ];
}
