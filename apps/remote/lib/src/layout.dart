import 'package:flutter/widgets.dart';

/// Come si dispongono le cose, secondo lo schermo.
enum FormFactor {
  /// Telefono: una colonna, elenco e contenuto uno alla volta.
  phone,

  /// Tablet in orizzontale: strofe affiancate.
  wide,

  /// Tablet in verticale: strofe una sopra l'altra.
  tall;

  static FormFactor of(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    if (size.width < 700) return phone;
    return size.width > size.height ? wide : tall;
  }

  bool get isPhone => this == phone;

  /// Lo spazio tra le parti di una sezione.
  double get gap => isPhone ? 14 : 18;

  /// Lo spazio ai lati della pagina.
  double get side => isPhone ? 20 : 36;
  double get top => isPhone ? 12 : 24;
  double get bottom => isPhone ? 14 : 24;

  /// Le parole in modalità Canto, prima dell'ingrandimento scelto.
  double get verseSize => switch (this) {
    phone => 28,
    wide => 40,
    tall => 44,
  };

  /// L'elenco accanto al contenuto, sul tablet.
  double get listWidth => this == wide ? 360 : 312;

  /// I pulsanti per andare avanti e indietro, sul tablet.
  double get stepsWidth => this == wide ? 460 : 400;
}
