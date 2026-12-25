/// La versione di questa app. Un test controlla che sia la stessa dei
/// `pubspec.yaml` delle due app: si alzano insieme, vedi `docs/rilascio.md`.
const appVersion = '0.3.0';

/// Vero se [version] viene dopo [than]. Ciò che non è una versione come "1.2.3"
/// non è mai più nuovo.
bool isNewer(String version, {required String than}) {
  final (a, b) = (_parts(version), _parts(than));
  if (a == null || b == null) return false;
  for (var i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}

List<int>? _parts(String version) {
  final match = RegExp(r'^(\d+)\.(\d+)\.(\d+)$').firstMatch(version);
  if (match == null) return null;
  return [for (var i = 1; i <= 3; i++) int.parse(match[i]!)];
}
