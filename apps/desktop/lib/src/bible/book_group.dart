import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';

/// I gruppi del motore e quelli della base grafica hanno gli stessi nomi.
BookGroup? groupOf(BookItem book) => switch (book.group) {
  null => null,
  BookGroupKind.pentateuch => BookGroup.pentateuch,
  BookGroupKind.history => BookGroup.history,
  BookGroupKind.poetry => BookGroup.poetry,
  BookGroupKind.majorProphets => BookGroup.majorProphets,
  BookGroupKind.minorProphets => BookGroup.minorProphets,
  BookGroupKind.gospelsAndActs => BookGroup.gospelsAndActs,
  BookGroupKind.paul => BookGroup.paul,
  BookGroupKind.otherLetters => BookGroup.otherLetters,
};
