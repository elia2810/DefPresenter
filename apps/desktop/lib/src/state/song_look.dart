import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// L'aspetto fatto apposta per un canto: per tutte le sue slide, o solo per
/// alcune.
///
/// Le slide non sono salvate da nessuna parte, quindi una slide si riconosce
/// dalle sue parole: un ritornello ripetuto cambia tutte le volte che torna. Se le
/// parole cambiano, quella slide torna come le altre.
@immutable
class SongLook {
  const SongLook({this.theme, this.slides = const {}});

  /// `null` se non c'è un aspetto fatto apposta, o se non si capisce.
  static SongLook? parse(String? text) {
    if (text == null) return null;
    try {
      final json = jsonDecode(text);
      if (json is! Map<String, dynamic>) return null;
      return SongLook(
        theme: SlideTheme.parse(json['theme']),
        slides: {
          if (json['slides'] case final List<dynamic> slides)
            for (final slide in slides)
              if (slide case {'text': final String text, 'theme': final theme})
                text: ?SlideTheme.parse(theme),
        },
      );
    } on FormatException {
      return null;
    }
  }

  /// `null` se cambiano solo alcune slide.
  final SlideTheme? theme;

  /// L'aspetto delle slide diverse, date le loro parole.
  final Map<String, SlideTheme> slides;

  bool get isEmpty => theme == null && slides.isEmpty;

  Iterable<String> get files => [
    ...?theme?.files,
    for (final theme in slides.values) ...theme.files,
  ];

  /// Il testo da salvare. `null` se non c'è niente di diverso.
  String? get text => isEmpty
      ? null
      : jsonEncode({
          'theme': ?theme,
          if (slides.isNotEmpty)
            'slides': [
              for (final MapEntry(:key, :value) in slides.entries)
                {'text': key, 'theme': value},
            ],
        });

  @override
  bool operator ==(Object other) =>
      other is SongLook &&
      other.theme == theme &&
      mapEquals(other.slides, slides);

  @override
  int get hashCode => Object.hash(theme, Object.hashAll(slides.keys));
}

/// Come si vede ogni slide di un canto.
@immutable
class SongStyle {
  const SongStyle(this.base, [this.look]);

  /// Il suo tema, quello della categoria o quello dei canti.
  final SlideTheme base;
  final SongLook? look;

  /// Il tema della slide con queste parole.
  SlideTheme of(String text) => look?.slides[text] ?? look?.theme ?? base;
}
