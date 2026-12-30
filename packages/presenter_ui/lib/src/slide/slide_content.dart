import 'package:flutter/foundation.dart';

import 'slide_theme.dart';

/// Ciò che dice una slide: il tema decide cosa farne vedere e dove.
@immutable
class SlideContent {
  const SlideContent({
    this.text = '',
    this.label = '',
    this.title = '',
    this.author = '',
    this.reference,
    this.index = 0,
    this.total = 1,
  });

  /// Quando non si presenta nulla.
  static const empty = SlideContent();

  /// Un canto e un versetto qualsiasi, per far vedere com'è un tema.
  static const sample = SlideContent(
    text: 'Così si vedono\nle parole di un canto\nsul proiettore',
    label: 'Strofa 1',
    title: 'Titolo del canto',
    author: 'Autore',
    index: 1,
    total: 5,
  );
  static const longSample = SlideContent(
    text:
        'Una strofa con più righe\nserve a vedere se ci sta tutta,\n'
        'anche quando le parole\nsono tante e il posto è poco.\n'
        'Se non basta, il testo\nsi rimpicciolisce da solo.',
    label: 'Strofa 2',
    title: 'Titolo del canto',
    author: 'Autore',
    index: 2,
    total: 5,
  );
  static const verseSample = SlideContent(
    text:
        'Qui si vede un versetto della Bibbia, di lunghezza media, che va a '
        'capo da solo dove serve.',
    label: 'Versetto 16',
    author: 'La tua Bibbia',
    reference: 'Giovanni 3:16',
    index: 15,
    total: 36,
  );

  static const longVerseSample = SlideContent(
    text:
        'Questo invece è un versetto lungo, scritto solo per vedere come si '
        'comporta il tema quando le parole sono tante: le righe vanno a capo '
        'da sole e il testo si rimpicciolisce finché non sta tutto dentro al '
        'suo riquadro, senza mai uscire dallo schermo.',
    label: 'Versetto 17',
    author: 'La tua Bibbia',
    reference: 'Giovanni 3:17',
    index: 16,
    total: 36,
  );

  final String text;

  /// "Strofa 1", oppure "Versetto 16".
  final String label;
  final String title;

  /// L'autore del canto, o il nome della Bibbia.
  final String author;

  /// Solo per i versetti, per esempio "Giovanni 3:16".
  final String? reference;

  /// A che punto si è, tra quante slide.
  final int index;
  final int total;

  bool get isVerse => reference != null;

  /// Ciò che di questa slide si vede in [element]. `null` se non c'è nulla da
  /// mostrare, e uguale tra due slide se l'elemento non deve cambiare.
  Object? shownIn(SlideElement element) {
    String? some(String text) => text.trim().isEmpty ? null : text;
    return switch (element.kind) {
      ElementKind.words => some(text),
      ElementKind.title when element.versesOnly => reference,
      ElementKind.title => some(reference ?? title),
      ElementKind.author => some(author),
      ElementKind.label => some(label),
      ElementKind.dots => total > 1 ? (index, total) : null,
      ElementKind.free => some(element.text),
      ElementKind.image || ElementKind.video => element.file,
      ElementKind.qr => some(element.code),
      ElementKind.shape ||
      ElementKind.clock ||
      ElementKind.date ||
      ElementKind.count => element.kind,
    };
  }

  @override
  bool operator ==(Object other) =>
      other is SlideContent &&
      other.text == text &&
      other.label == label &&
      other.title == title &&
      other.author == author &&
      other.reference == reference &&
      other.index == index &&
      other.total == total;

  @override
  int get hashCode =>
      Object.hash(text, label, title, author, reference, index, total);
}
