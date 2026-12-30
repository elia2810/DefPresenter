import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../theme/colors.dart';
import '../wallpaper/wallpaper.dart';
import 'backdrop.dart';

/// Cosa c'è dietro agli elementi di una slide.
enum SlideBackground {
  color,
  drawing,
  image,
  video,

  /// Niente: in una diretta dietro alle parole c'è la telecamera. Su uno schermo
  /// vero resta nero.
  none,
}

/// I caratteri delle slide. Stanno dentro le app: così la slide è uguale su ogni
/// PC, telefono e tablet.
enum SlideFont {
  figtree('Figtree', 'packages/presenter_ui/Figtree', FontWeight.w600),
  serif('Con grazie', 'packages/presenter_ui/NotoSerif', FontWeight.w700),
  condensed(
    'Stretto',
    'packages/presenter_ui/RobotoCondensed',
    FontWeight.w700,
  );

  const SlideFont(this.label, this.family, this.weight);

  final String label;
  final String family;
  final FontWeight weight;
}

/// Ciò che si può mettere su una slide.
enum ElementKind {
  words('Strofa o versetto', isText: true, fromContent: true),
  title('Titolo o riferimento', isText: true, fromContent: true),
  author('Autore', isText: true, fromContent: true),
  label('Nome della strofa', isText: true, fromContent: true),
  dots('A che punto sei', fromContent: true),
  free('Testo libero', isText: true),
  image('Immagine o logo'),
  video('Video'),
  shape('Forma'),
  qr('Codice QR'),
  clock('Orologio', isText: true),
  date('Data', isText: true),
  count('Conto alla rovescia', isText: true);

  const ElementKind(
    this.caption, {
    this.isText = false,
    this.fromContent = false,
  });

  /// Il nome da mostrare.
  final String caption;

  /// È una scritta: ha carattere, grandezza e allineamento.
  final bool isText;

  /// Ha un file nella cartella della libreria.
  bool get isFile => this == image || this == video;

  /// Viene dal canto o dalla Bibbia, quindi cambia da una slide all'altra.
  final bool fromContent;
}

enum ElementShape {
  line('Linea'),
  rectangle('Riquadro'),
  circle('Cerchio'),
  star('Stella'),
  cross('Croce');

  const ElementShape(this.label);

  final String label;
}

enum HorizontalAlign {
  left('Sinistra', -1, TextAlign.left),
  center('Centro', 0, TextAlign.center),
  right('Destra', 1, TextAlign.right);

  const HorizontalAlign(this.label, this.x, this.text);

  final String label;
  final double x;
  final TextAlign text;
}

enum VerticalPlace {
  top('Alto', -1),
  middle('Mezzo', 0),
  bottom('Basso', 1);

  const VerticalPlace(this.label, this.y);

  final String label;
  final double y;
}

/// Un elemento della slide. Posizione e misura sono in percento dello schermo.
@immutable
class SlideElement {
  const SlideElement({
    required this.id,
    required this.kind,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    this.size = usualSize,
    this.font = SlideFont.figtree,
    this.ink = const Color(0xFFFFFFFF),
    this.align = HorizontalAlign.center,
    this.vertical = VerticalPlace.middle,
    this.shadow = false,
    this.outline = false,
    this.uppercase = false,
    this.line,
    this.spacing = 0,
    this.box = 0,
    this.boxInk = const Color(0xFF000000),
    this.boxLines = false,
    this.round = 0,
    this.edge = 0,
    this.edgeInk = const Color(0xFFFFFFFF),
    this.cover = false,
    this.opacity = 100,
    this.shape = ElementShape.line,
    this.text = '',
    this.code = '',
    this.image,
    this.video,
    this.versesOnly = false,
    this.hidden = false,
    this.locked = false,
  });

  /// Uno nuovo, al suo posto solito.
  factory SlideElement.fresh(ElementKind kind, String id) {
    SlideElement at(
      double x,
      double y,
      double w,
      double h, {
      double size = usualSize,
      HorizontalAlign align = HorizontalAlign.center,
      String text = '',
    }) => SlideElement(
      id: id,
      kind: kind,
      x: x,
      y: y,
      w: w,
      h: h,
      size: size,
      align: align,
      text: text,
    );
    const left = HorizontalAlign.left;
    return switch (kind) {
      ElementKind.words => at(5, 6.67, 90, 86.67),
      ElementKind.title => at(10, 6, 80, 7, size: 2.4),
      ElementKind.author => at(10, 84, 80, 6, size: 2),
      ElementKind.label => at(4, 88, 24, 6, size: 2, align: left),
      ElementKind.dots => at(40, 92, 20, 4),
      ElementKind.free => at(25, 44, 50, 12, size: 3.4, text: 'Scrivi qui'),
      ElementKind.image => at(84, 6, 11, 19),
      ElementKind.video => at(60, 10, 34, 34),
      ElementKind.shape => at(40, 48, 20, 1),
      ElementKind.qr => at(85, 72, 11, 20),
      ElementKind.clock => at(4, 6, 14, 8, size: 3, align: left),
      ElementKind.date => at(
        62,
        5,
        34,
        7,
        size: 2.2,
        align: HorizontalAlign.right,
      ),
      ElementKind.count => at(35, 40, 30, 20, size: 9, text: '10:30'),
    };
  }

  /// `null` se non si capisce che cos'è: un elemento di una versione più nuova
  /// si salta, e il resto della slide si vede.
  static SlideElement? parse(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final kind = ElementKind.values.asNameMap()[json['kind']];
    final id = readText(json['id']);
    if (kind == null || id.isEmpty) return null;
    final usual = SlideElement.fresh(kind, id);
    return SlideElement(
      id: id,
      kind: kind,
      x: readDouble(json['x'], usual.x, -100, 100),
      y: readDouble(json['y'], usual.y, -100, 100),
      w: readDouble(json['w'], usual.w, leastWidth, 200),
      h: readDouble(json['h'], usual.h, leastHeight, 200),
      size: readDouble(json['size'], usualSize, leastSize, mostSize),
      font: readChoice(SlideFont.values, json['font'], SlideFont.figtree),
      ink: readColor(json['ink']) ?? const Color(0xFFFFFFFF),
      align: readChoice(
        HorizontalAlign.values,
        json['align'],
        HorizontalAlign.center,
      ),
      vertical: readChoice(
        VerticalPlace.values,
        json['vertical'],
        VerticalPlace.middle,
      ),
      shadow: json['shadow'] == true,
      outline: json['outline'] == true,
      uppercase: json['uppercase'] == true,
      line: switch (json['line']) {
        final num line when line.isFinite => line.toDouble().clamp(
          leastLine,
          mostLine,
        ),
        _ => null,
      },
      spacing: readInt(json['spacing'], 0, leastSpacing, mostSpacing),
      box: readInt(json['box'], 0, 0, mostBox),
      boxInk: readColor(json['box_ink']) ?? const Color(0xFF000000),
      boxLines: json['box_lines'] == true,
      round: readInt(json['round'], 0, 0, mostRound),
      edge: readDouble(json['edge'], 0, 0, mostEdge),
      edgeInk: readColor(json['edge_ink']) ?? const Color(0xFFFFFFFF),
      cover: json['cover'] == true,
      opacity: readInt(json['opacity'], 100, leastOpacity, 100),
      shape: readChoice(ElementShape.values, json['shape'], ElementShape.line),
      text: readText(json['text']),
      code: readText(json['code']),
      image: mediaName(json['image']),
      video: mediaName(json['video']),
      versesOnly: json['verses_only'] == true,
      // Le parole ci sono sempre.
      hidden: json['hidden'] == true && kind != ElementKind.words,
      locked: json['locked'] == true,
    );
  }

  /// Unico dentro al suo tema.
  final String id;
  final ElementKind kind;
  final double x;
  final double y;
  final double w;
  final double h;

  /// La grandezza massima del testo, in percento della larghezza dello schermo.
  /// Se non ci sta si rimpicciolisce da solo.
  final double size;
  final SlideFont font;
  final Color ink;
  final HorizontalAlign align;
  final VerticalPlace vertical;
  final bool shadow;
  final bool outline;
  final bool uppercase;

  /// Lo spazio tra una riga e l'altra, per quante volte è alta la scritta. Con
  /// `null` quello solito.
  final double? line;

  /// Lo spazio in più tra le lettere, in percento della loro grandezza.
  final int spacing;

  /// Quanto si vede lo sfondo dietro alla scritta, da 0 a [mostBox], il suo
  /// colore, e se sta dietro a ogni riga invece che a tutto il riquadro.
  final int box;
  final Color boxInk;
  final bool boxLines;

  /// Gli angoli tondi di forme, immagini e video, in percento del lato corto.
  final int round;

  /// Il bordo di una forma, in percento della larghezza dello schermo.
  final double edge;
  final Color edgeInk;

  /// Un'immagine o un video che riempie il suo riquadro, invece di starci dentro
  /// per intero.
  final bool cover;
  final int opacity;
  final ElementShape shape;

  /// La scritta di un testo libero, l'indirizzo di un QR, oppure l'ora a cui
  /// arriva un conto alla rovescia, come "10:30".
  final String text;

  /// I quadretti del QR, già calcolati: vedi [QrCode].
  final String code;

  /// I nomi dei file nella cartella della libreria.
  final String? image;
  final String? video;

  /// Il titolo si vede solo con la Bibbia, e allora le parole gli fanno posto.
  final bool versesOnly;
  final bool hidden;

  /// Non si sposta trascinandolo.
  final bool locked;

  static const usualSize = 6.25;
  static const leastSize = 1.5;
  static const mostSize = 10.0;
  static const leastWidth = 3.0;
  static const leastHeight = 0.5;
  static const leastLine = 0.9;
  static const mostLine = 2.0;
  static const leastSpacing = -5;
  static const mostSpacing = 30;
  static const mostBox = 100;
  static const mostRound = 50;
  static const mostEdge = 2.0;
  static const leastOpacity = 10;

  double get lineHeight => line ?? _usualLine;

  /// Il file che gli serve, se ce n'è uno.
  String? get file => kind == ElementKind.video ? video : image;

  /// La scritta come si vede.
  String shown(String text) => uppercase ? text.toUpperCase() : text;

  SlideElement copyWith({
    String? id,
    double? x,
    double? y,
    double? w,
    double? h,
    double? size,
    SlideFont? font,
    Color? ink,
    HorizontalAlign? align,
    VerticalPlace? vertical,
    bool? shadow,
    bool? outline,
    bool? uppercase,
    double? line,
    int? spacing,
    int? box,
    Color? boxInk,
    bool? boxLines,
    int? round,
    double? edge,
    Color? edgeInk,
    bool? cover,
    int? opacity,
    ElementShape? shape,
    String? text,
    String? code,
    String? image,
    String? video,
    bool? versesOnly,
    bool? hidden,
    bool? locked,
  }) => SlideElement(
    id: id ?? this.id,
    kind: kind,
    x: x ?? this.x,
    y: y ?? this.y,
    w: w ?? this.w,
    h: h ?? this.h,
    size: size ?? this.size,
    font: font ?? this.font,
    ink: ink ?? this.ink,
    align: align ?? this.align,
    vertical: vertical ?? this.vertical,
    shadow: shadow ?? this.shadow,
    outline: outline ?? this.outline,
    uppercase: uppercase ?? this.uppercase,
    line: line ?? this.line,
    spacing: spacing ?? this.spacing,
    box: box ?? this.box,
    boxInk: boxInk ?? this.boxInk,
    boxLines: boxLines ?? this.boxLines,
    round: round ?? this.round,
    edge: edge ?? this.edge,
    edgeInk: edgeInk ?? this.edgeInk,
    cover: cover ?? this.cover,
    opacity: opacity ?? this.opacity,
    shape: shape ?? this.shape,
    text: text ?? this.text,
    code: code ?? this.code,
    image: image ?? this.image,
    video: video ?? this.video,
    versesOnly: versesOnly ?? this.versesOnly,
    hidden: hidden ?? this.hidden,
    locked: locked ?? this.locked,
  );

  /// Solo ciò che non è come al solito: viaggia a ogni cambio di slide.
  Map<String, Object> toJson() => {
    'id': id,
    'kind': kind.name,
    'x': _round(x),
    'y': _round(y),
    'w': _round(w),
    'h': _round(h),
    if (kind.isText) ...{
      'size': _round(size),
      if (font != SlideFont.figtree) 'font': font.name,
      if (align != HorizontalAlign.center) 'align': align.name,
      if (vertical != VerticalPlace.middle) 'vertical': vertical.name,
      if (shadow) 'shadow': true,
      if (outline) 'outline': true,
      if (uppercase) 'uppercase': true,
      if (line case final line? when line != _usualLine) 'line': _round(line),
      if (spacing != 0) 'spacing': spacing,
      if (box > 0) 'box': box,
      if (boxInk != const Color(0xFF000000)) 'box_ink': colorHex(boxInk),
      if (boxLines) 'box_lines': true,
    },
    if (ink != const Color(0xFFFFFFFF)) 'ink': colorHex(ink),
    if (opacity < 100) 'opacity': opacity,
    if (round > 0) 'round': round,
    if (kind == ElementKind.shape) ...{
      'shape': shape.name,
      if (edge > 0) 'edge': _round(edge),
      if (edgeInk != const Color(0xFFFFFFFF)) 'edge_ink': colorHex(edgeInk),
    },
    if (cover) 'cover': true,
    if (text.isNotEmpty) 'text': text,
    if (code.isNotEmpty) 'code': code,
    'image': ?image,
    'video': ?video,
    if (versesOnly) 'verses_only': true,
    if (hidden) 'hidden': true,
    if (locked) 'locked': true,
  };

  double get _usualLine => kind == ElementKind.words ? 1.35 : 1.2;

  static double _round(double value) => (value * 100).round() / 100;

  @override
  bool operator ==(Object other) =>
      other is SlideElement && mapEquals(other.toJson(), toJson());

  @override
  int get hashCode => Object.hash(id, kind, x, y, w, h, text);
}

/// L'aspetto delle slide: uno sfondo e gli elementi sopra, dal più lontano al
/// più vicino. Si compone nell'editor dei temi.
@immutable
class SlideTheme {
  const SlideTheme({
    required this.id,
    required this.name,
    this.background = SlideBackground.color,
    this.color = const Color(0xFF000000),
    this.drawing = WallpaperKind.hills,
    this.tint = Tint.graphite,
    this.image,
    this.video,
    this.dim = 30,
    required this.elements,
  });

  /// Bianco su nero: l'aspetto di quando non si è scelto nulla.
  static const classic = SlideTheme(
    id: 'classico',
    name: 'Classico',
    elements: [
      SlideElement(
        id: 'parole',
        kind: ElementKind.words,
        x: 5,
        y: 6.67,
        w: 90,
        h: 86.67,
      ),
      SlideElement(
        id: 'riferimento',
        kind: ElementKind.title,
        x: 5,
        y: 85.19,
        w: 90,
        h: 8.15,
        size: 2.08,
        opacity: 74,
        vertical: VerticalPlace.bottom,
        versesOnly: true,
      ),
    ],
  );

  /// I temi di partenza. Si possono cambiare come tutti gli altri.
  static const samples = [
    classic,
    SlideTheme(
      id: 'colline',
      name: 'Colline',
      background: SlideBackground.drawing,
      dim: 25,
      elements: [
        SlideElement(
          id: 'parole',
          kind: ElementKind.words,
          x: 10,
          y: 12,
          w: 80,
          h: 70,
          size: 5.8,
          shadow: true,
        ),
        SlideElement(
          id: 'titolo',
          kind: ElementKind.title,
          x: 5,
          y: 88,
          w: 60,
          h: 6,
          size: 2,
          align: HorizontalAlign.left,
          opacity: 85,
        ),
        SlideElement(
          id: 'punto',
          kind: ElementKind.dots,
          x: 77,
          y: 89,
          w: 18,
          h: 4,
        ),
      ],
    ),
    SlideTheme(
      id: 'carta',
      name: 'Carta',
      color: Color(0xFFF6F1E7),
      elements: [
        SlideElement(
          id: 'titolo',
          kind: ElementKind.title,
          x: 10,
          y: 8,
          w: 80,
          h: 7,
          size: 2.3,
          font: SlideFont.serif,
          ink: Color(0xFF7A4A32),
        ),
        SlideElement(
          id: 'linea',
          kind: ElementKind.shape,
          x: 45,
          y: 17,
          w: 10,
          h: 0.5,
          ink: Color(0xFF7A4A32),
        ),
        SlideElement(
          id: 'parole',
          kind: ElementKind.words,
          x: 10,
          y: 22,
          w: 80,
          h: 66,
          size: 5.4,
          font: SlideFont.serif,
          ink: Color(0xFF2A2320),
        ),
      ],
    ),
    SlideTheme(
      id: 'stelle',
      name: 'Notte di stelle',
      background: SlideBackground.drawing,
      drawing: WallpaperKind.stars,
      tint: Tint.night,
      dim: 10,
      elements: [
        SlideElement(
          id: 'stella',
          kind: ElementKind.shape,
          x: 47,
          y: 6,
          w: 6,
          h: 10,
          shape: ElementShape.star,
          ink: Color(0xFFFFC9AD),
        ),
        SlideElement(
          id: 'parole',
          kind: ElementKind.words,
          x: 10,
          y: 20,
          w: 80,
          h: 60,
          size: 5.6,
          font: SlideFont.serif,
          shadow: true,
        ),
        SlideElement(
          id: 'titolo',
          kind: ElementKind.title,
          x: 20,
          y: 86,
          w: 60,
          h: 7,
          size: 2.3,
          font: SlideFont.serif,
          ink: Color(0xFFFFC9AD),
        ),
      ],
    ),
    SlideTheme(
      id: 'tramonto',
      name: 'Tramonto',
      background: SlideBackground.drawing,
      tint: Tint.dusk,
      dim: 15,
      elements: [
        SlideElement(
          id: 'parole',
          kind: ElementKind.words,
          x: 10,
          y: 12,
          w: 80,
          h: 70,
          size: 5.8,
          shadow: true,
        ),
        SlideElement(
          id: 'titolo',
          kind: ElementKind.title,
          x: 20,
          y: 86,
          w: 60,
          h: 7,
          size: 2.2,
          ink: Color(0xFFFFC9AD),
        ),
      ],
    ),
    SlideTheme(
      id: 'fascia',
      name: 'Fascia in basso',
      background: SlideBackground.drawing,
      drawing: WallpaperKind.arches,
      dim: 0,
      elements: [
        SlideElement(
          id: 'parole',
          kind: ElementKind.words,
          x: 5,
          y: 56,
          w: 90,
          h: 37,
          size: 4.4,
          align: HorizontalAlign.left,
          box: 65,
        ),
      ],
    ),
    SlideTheme(
      id: 'bambini',
      name: 'Bambini',
      background: SlideBackground.drawing,
      drawing: WallpaperKind.rays,
      tint: Tint.plum,
      dim: 0,
      elements: [
        SlideElement(
          id: 'parole',
          kind: ElementKind.words,
          x: 8,
          y: 15,
          w: 84,
          h: 72,
          size: 7.4,
          ink: Color(0xFFFFE08A),
          outline: true,
        ),
        SlideElement(
          id: 'strofa',
          kind: ElementKind.label,
          x: 5,
          y: 5,
          w: 40,
          h: 7,
          size: 2.6,
          align: HorizontalAlign.left,
        ),
      ],
    ),
    SlideTheme(
      id: 'lettura',
      name: 'Lettura',
      color: Color(0xFF252528),
      elements: [
        SlideElement(
          id: 'parole',
          kind: ElementKind.words,
          x: 10,
          y: 10,
          w: 80,
          h: 68,
          size: 5,
          font: SlideFont.serif,
        ),
        SlideElement(
          id: 'titolo',
          kind: ElementKind.title,
          x: 10,
          y: 83,
          w: 80,
          h: 8,
          size: 2.8,
          ink: Color(0xFFFFC9AD),
        ),
      ],
    ),
  ];

  /// Quello che non si capisce vale come nel classico. `null` se non è proprio
  /// un tema.
  ///
  /// Uno stile salvato fino alla 0.3 non ha elementi: diventa un tema che si
  /// vede allo stesso modo.
  static SlideTheme? parse(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final id = readText(json['id']);
    if (id.isEmpty) return null;
    return SlideTheme(
      id: id,
      name: readText(json['name']),
      background: readChoice(
        SlideBackground.values,
        json['background'],
        classic.background,
      ),
      color: readColor(json['color']) ?? classic.color,
      drawing: readChoice(
        WallpaperKind.values,
        json['drawing'],
        classic.drawing,
      ),
      tint: readChoice(Tint.values, json['tint'], classic.tint),
      image: mediaName(json['image']),
      video: mediaName(json['video']),
      dim: readInt(json['dim'], classic.dim, 0, mostDim),
      elements: switch (json['elements']) {
        final List<dynamic> list => _elements(list),
        _ => _fromStyle(json),
      },
    );
  }

  /// Le parole ci sono sempre, e una volta sola.
  static List<SlideElement> _elements(List<dynamic> json) {
    final ids = <String>{};
    var words = false;
    final elements = <SlideElement>[];
    for (final item in json) {
      final element = SlideElement.parse(item);
      if (element == null || !ids.add(element.id)) continue;
      if (element.kind == ElementKind.words) {
        if (words) continue;
        words = true;
      }
      elements.add(element);
    }
    return words ? elements : [classic.words, ...elements];
  }

  static List<SlideElement> _fromStyle(Map<String, dynamic> json) {
    final align = json['left'] == true
        ? HorizontalAlign.left
        : HorizontalAlign.center;
    final font = readChoice(SlideFont.values, json['font'], SlideFont.figtree);
    final ink = readColor(json['ink']) ?? classic.words.ink;
    final shadow = json['shadow'] == true;
    return [
      for (final element in classic.elements)
        element.kind == ElementKind.words
            ? element.copyWith(
                font: font,
                ink: ink,
                align: align,
                shadow: shadow,
                size:
                    SlideElement.usualSize *
                    readInt(json['size'], 100, 60, 120) /
                    100,
                vertical: json['bottom'] == true
                    ? VerticalPlace.bottom
                    : VerticalPlace.middle,
                uppercase: json['uppercase'] == true,
              )
            : element.copyWith(
                font: font,
                ink: ink,
                align: align,
                shadow: shadow,
              ),
    ];
  }

  final String id;
  final String name;
  final SlideBackground background;

  /// Con [SlideBackground.color].
  final Color color;

  /// Con [SlideBackground.drawing].
  final WallpaperKind drawing;
  final Tint tint;

  /// I nomi dei file, nella cartella della libreria.
  final String? image;
  final String? video;

  /// Quanto si scurisce lo sfondo, in percento. Non vale per un colore.
  final int dim;
  final List<SlideElement> elements;

  static const mostDim = 80;

  SlideElement get words =>
      elements.firstWhere((e) => e.kind == ElementKind.words);

  /// Tutti i file che usa.
  Iterable<String> get files => [
    ?image,
    ?video,
    for (final element in elements) ...[?element.image, ?element.video],
  ];

  Backdrop get backdrop => switch (background) {
    SlideBackground.color => Backdrop.color(color),
    SlideBackground.drawing => Backdrop.drawing(drawing, tint, dim: dim),
    SlideBackground.image => Backdrop.image(image, dim: dim),
    SlideBackground.video => Backdrop.video(video, dim: dim),
    SlideBackground.none => Backdrop.none,
  };

  /// Lo stesso tema con [element] al posto di quello con il suo id.
  SlideTheme withElement(SlideElement element) => copyWith(
    elements: [
      for (final other in elements) other.id == element.id ? element : other,
    ],
  );

  SlideTheme copyWith({
    String? id,
    String? name,
    SlideBackground? background,
    Color? color,
    WallpaperKind? drawing,
    Tint? tint,
    String? image,
    String? video,
    int? dim,
    List<SlideElement>? elements,
  }) => SlideTheme(
    id: id ?? this.id,
    name: name ?? this.name,
    background: background ?? this.background,
    color: color ?? this.color,
    drawing: drawing ?? this.drawing,
    tint: tint ?? this.tint,
    image: image ?? this.image,
    video: video ?? this.video,
    dim: dim ?? this.dim,
    elements: elements ?? this.elements,
  );

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'background': background.name,
    'color': colorHex(color),
    'drawing': drawing.name,
    'tint': tint.name,
    'image': ?image,
    'video': ?video,
    'dim': dim,
    // Un telefono con la 0.3 non conosce gli elementi: così le parole si leggono
    // lo stesso anche lì.
    'ink': colorHex(words.ink),
    'font': words.font.name,
    'shadow': words.shadow,
    'uppercase': words.uppercase,
    'elements': [for (final element in elements) element.toJson()],
  };

  @override
  bool operator ==(Object other) =>
      other is SlideTheme &&
      other.id == id &&
      other.name == name &&
      other.background == background &&
      other.color == color &&
      other.drawing == drawing &&
      other.tint == tint &&
      other.image == image &&
      other.video == video &&
      other.dim == dim &&
      listEquals(other.elements, elements);

  @override
  int get hashCode =>
      Object.hash(id, name, background, color, Object.hashAll(elements));
}

/// I quadretti di un QR scritti in poco spazio: il lato, due punti, e quattro
/// quadretti per ogni cifra esadecimale.
abstract final class QrCode {
  static String pack(int side, List<bool> dark) {
    final digits = StringBuffer('$side:');
    for (var i = 0; i < dark.length; i += 4) {
      var digit = 0;
      for (var bit = 0; bit < 4; bit++) {
        if (i + bit < dark.length && dark[i + bit]) digit |= 8 >> bit;
      }
      digits.write(digit.toRadixString(16));
    }
    return '$digits';
  }

  /// Vuoto se non si capisce.
  static List<bool> unpack(String code) {
    final parts = code.split(':');
    final side = int.tryParse(parts.first) ?? 0;
    if (parts.length != 2 || side < 1 || side > 200) return const [];
    final dark = <bool>[];
    for (final digit in parts.last.split('')) {
      final value = int.tryParse(digit, radix: 16);
      if (value == null) return const [];
      for (var bit = 0; bit < 4; bit++) {
        dark.add(value & (8 >> bit) != 0);
      }
    }
    final count = side * side;
    return dark.length < count ? const [] : dark.sublist(0, count);
  }
}
