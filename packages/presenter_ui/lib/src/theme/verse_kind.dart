/// Che cos'è una parte di un canto. Nel testo resta un nome come `[Ritornello]`:
/// qui c'è solo il modo di riconoscerlo e di dargli un colore.
enum VerseKind {
  verse('Strofa', 262),
  chorus('Ritornello', 55),
  preChorus('Pre-ritornello', 160),
  bridge('Bridge', 305),
  intro('Intro', 105),
  ending('Finale', 15);

  const VerseKind(this.label, this.hue);

  final String label;

  /// La tinta dell'etichetta.
  final double hue;

  /// Altri nomi per la stessa cosa, come li scrive chi importa.
  static const _others = {'ponte': bridge, 'coro': chorus, 'coda': ending};

  /// Dal nome di una slide, anche con un numero o altro dopo. `null` se è un
  /// nome libero o non ce l'ha.
  static VerseKind? of(String label) {
    final word = label.trim().split(' ').first.toLowerCase();
    return _others[word] ??
        values.where((k) => k.label.toLowerCase() == word).firstOrNull;
  }
}
