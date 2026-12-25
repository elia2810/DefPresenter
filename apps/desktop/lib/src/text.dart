/// Piccoli aiuti per scrivere numeri, nomi di file e lingue in italiano.
library;

/// "1 canto", "1.189 canti".
String countOf(int count, String one, String many) =>
    '${formatCount(count)} ${count == 1 ? one : many}';

/// Con il punto ogni tre cifre.
String formatCount(int count) =>
    '$count'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '.');

/// L'ultima parte di un percorso di Windows.
String fileName(String path) => path
    .split(RegExp(r'[\\/]'))
    .lastWhere((part) => part.isNotEmpty, orElse: () => path);

/// "italiano" da "it". Un codice sconosciuto resta com'è.
String languageName(String code) =>
    const {
      'it': 'italiano',
      'en': 'inglese',
      'es': 'spagnolo',
      'fr': 'francese',
      'de': 'tedesco',
      'pt': 'portoghese',
      'ro': 'rumeno',
      'sq': 'albanese',
      'la': 'latino',
      'el': 'greco',
      'he': 'ebraico',
      'ru': 'russo',
      'uk': 'ucraino',
      'zh': 'cinese',
      'ar': 'arabo',
    }[code] ??
    code;
