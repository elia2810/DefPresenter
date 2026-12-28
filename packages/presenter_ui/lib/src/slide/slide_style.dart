import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../theme/colors.dart';
import '../wallpaper/wallpaper.dart';

/// Cosa c'è dietro al testo di una slide.
enum SlideBackground { color, drawing, image, video }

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

/// L'aspetto delle slide proiettate. Si crea nelle impostazioni.
@immutable
class SlideStyle {
  const SlideStyle({
    required this.id,
    required this.name,
    this.background = SlideBackground.color,
    this.color = const Color(0xFF000000),
    this.drawing = WallpaperKind.hills,
    this.tint = Tint.petrol,
    this.image,
    this.video,
    this.dim = 30,
    this.font = SlideFont.figtree,
    this.ink = const Color(0xFFFFFFFF),
    this.size = 100,
    this.left = false,
    this.bottom = false,
    this.shadow = false,
    this.uppercase = false,
  });

  /// Bianco su nero: l'aspetto di quando non si è scelto nulla.
  static const classic = SlideStyle(id: 'classico', name: 'Classico');

  /// Gli stili di partenza. Si possono cambiare come tutti gli altri.
  static const samples = [
    classic,
    SlideStyle(
      id: 'colline',
      name: 'Colline',
      background: SlideBackground.drawing,
      shadow: true,
    ),
    SlideStyle(
      id: 'carta',
      name: 'Carta',
      color: Color(0xFFF6F1E7),
      ink: Color(0xFF1D2A30),
      font: SlideFont.serif,
      size: 95,
    ),
    SlideStyle(
      id: 'stelle',
      name: 'Stelle',
      background: SlideBackground.drawing,
      drawing: WallpaperKind.stars,
      tint: Tint.night,
      font: SlideFont.condensed,
      size: 110,
      left: true,
      bottom: true,
      shadow: true,
      uppercase: true,
    ),
  ];

  /// Quello che non si capisce, per esempio di una versione più nuova, vale come
  /// nello stile classico. `null` se non è proprio uno stile.
  static SlideStyle? parse(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final id = json['id'];
    if (id is! String || id.isEmpty) return null;
    return SlideStyle(
      id: id,
      name: _text(json['name']) ?? '',
      background: _choice(
        SlideBackground.values,
        json['background'],
        classic.background,
      ),
      color: _color(json['color']) ?? classic.color,
      drawing: _choice(WallpaperKind.values, json['drawing'], classic.drawing),
      tint: _choice(Tint.values, json['tint'], classic.tint),
      image: mediaName(json['image']),
      video: mediaName(json['video']),
      dim: _number(json['dim'], classic.dim, leastDim, mostDim),
      font: _choice(SlideFont.values, json['font'], classic.font),
      ink: _color(json['ink']) ?? classic.ink,
      size: _number(json['size'], classic.size, leastSize, mostSize),
      left: json['left'] == true,
      bottom: json['bottom'] == true,
      shadow: json['shadow'] == true,
      uppercase: json['uppercase'] == true,
    );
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
  final SlideFont font;
  final Color ink;

  /// La grandezza massima del testo, in percento di quella solita.
  final int size;

  /// A sinistra invece che al centro.
  final bool left;

  /// In basso invece che al centro.
  final bool bottom;
  final bool shadow;
  final bool uppercase;

  static const leastDim = 0;
  static const mostDim = 80;
  static const leastSize = 60;
  static const mostSize = 120;

  Backdrop get backdrop => switch (background) {
    SlideBackground.color => Backdrop.color(color),
    SlideBackground.drawing => Backdrop.drawing(drawing, tint, dim: dim),
    SlideBackground.image => Backdrop.image(image, dim: dim),
    SlideBackground.video => Backdrop.video(video, dim: dim),
  };

  /// Il testo come si vede.
  String shown(String text) => uppercase ? text.toUpperCase() : text;

  SlideStyle copyWith({
    String? id,
    String? name,
    SlideBackground? background,
    Color? color,
    WallpaperKind? drawing,
    Tint? tint,
    String? image,
    String? video,
    int? dim,
    SlideFont? font,
    Color? ink,
    int? size,
    bool? left,
    bool? bottom,
    bool? shadow,
    bool? uppercase,
  }) => SlideStyle(
    id: id ?? this.id,
    name: name ?? this.name,
    background: background ?? this.background,
    color: color ?? this.color,
    drawing: drawing ?? this.drawing,
    tint: tint ?? this.tint,
    image: image ?? this.image,
    video: video ?? this.video,
    dim: dim ?? this.dim,
    font: font ?? this.font,
    ink: ink ?? this.ink,
    size: size ?? this.size,
    left: left ?? this.left,
    bottom: bottom ?? this.bottom,
    shadow: shadow ?? this.shadow,
    uppercase: uppercase ?? this.uppercase,
  );

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'background': background.name,
    'color': _hex(color),
    'drawing': drawing.name,
    'tint': tint.name,
    'image': ?image,
    'video': ?video,
    'dim': dim,
    'font': font.name,
    'ink': _hex(ink),
    'size': size,
    'left': left,
    'bottom': bottom,
    'shadow': shadow,
    'uppercase': uppercase,
  };

  @override
  bool operator ==(Object other) =>
      other is SlideStyle && mapEquals(other.toJson(), toJson());

  @override
  int get hashCode => Object.hashAll(toJson().values);
}

/// Cosa si vede sul proiettore quando non si presenta nulla.
enum IdleKind { hills, stars, rays, arches, image, video, black }

@immutable
class IdleScreen {
  const IdleScreen({
    this.free = false,
    this.kind = IdleKind.hills,
    this.tint = Tint.petrol,
    this.moving = true,
    this.image,
    this.video,
  });

  /// Ciò che non si capisce vale come se non si fosse scelto nulla.
  factory IdleScreen.parse(Object? json) {
    const usual = IdleScreen();
    if (json is! Map<String, dynamic>) return usual;
    return IdleScreen(
      free: json['free'] == true,
      kind: _choice(IdleKind.values, json['kind'], usual.kind),
      tint: _choice(Tint.values, json['tint'], usual.tint),
      moving: json['moving'] != false,
      image: mediaName(json['image']),
      video: mediaName(json['video']),
    );
  }

  /// Il proiettore resta libero: si vede Windows, e la slide compare solo
  /// mentre si presenta. Chi lo rispecchia non ha un Windows da mostrare e usa
  /// [backdrop].
  final bool free;
  final IdleKind kind;

  /// Per i disegni.
  final Tint tint;
  final bool moving;

  /// I nomi dei file, nella cartella della libreria.
  final String? image;
  final String? video;

  bool get isBlack => switch (kind) {
    IdleKind.black => true,
    IdleKind.image => image == null,
    IdleKind.video => video == null,
    _ => false,
  };

  Backdrop get backdrop => switch (kind) {
    IdleKind.hills => _drawing(WallpaperKind.hills),
    IdleKind.stars => _drawing(WallpaperKind.stars),
    IdleKind.rays => _drawing(WallpaperKind.rays),
    IdleKind.arches => _drawing(WallpaperKind.arches),
    IdleKind.image => Backdrop.image(image),
    IdleKind.video => Backdrop.video(video),
    IdleKind.black => Backdrop.black,
  };

  Backdrop _drawing(WallpaperKind kind) =>
      Backdrop.drawing(kind, tint, moving: moving);

  IdleScreen copyWith({
    bool? free,
    IdleKind? kind,
    Tint? tint,
    bool? moving,
    String? image,
    String? video,
  }) => IdleScreen(
    free: free ?? this.free,
    kind: kind ?? this.kind,
    tint: tint ?? this.tint,
    moving: moving ?? this.moving,
    image: image ?? this.image,
    video: video ?? this.video,
  );

  Map<String, Object> toJson() => {
    if (free) 'free': true,
    'kind': kind.name,
    'tint': tint.name,
    'moving': moving,
    'image': ?image,
    'video': ?video,
  };
}

enum BackdropKind { color, drawing, image, video }

/// Uno sfondo già deciso. Due uguali sono lo stesso sfondo: passando da una slide
/// all'altra non riparte da capo.
@immutable
class Backdrop {
  const Backdrop._(
    this.kind, {
    this.color = const Color(0xFF000000),
    this.drawing = WallpaperKind.plain,
    this.tint = Tint.petrol,
    this.moving = false,
    this.file,
    this.dim = 0,
  });

  const Backdrop.color(Color color) : this._(BackdropKind.color, color: color);

  const Backdrop.drawing(
    WallpaperKind drawing,
    Tint tint, {
    bool moving = true,
    int dim = 0,
  }) : this._(
         BackdropKind.drawing,
         drawing: drawing,
         tint: tint,
         moving: moving,
         dim: dim,
       );

  const Backdrop.image(String? file, {int dim = 0})
    : this._(BackdropKind.image, file: file, dim: dim);

  const Backdrop.video(String? file, {int dim = 0})
    : this._(BackdropKind.video, file: file, dim: dim);

  static const black = Backdrop.color(Color(0xFF000000));

  final BackdropKind kind;
  final Color color;
  final WallpaperKind drawing;
  final Tint tint;
  final bool moving;
  final String? file;
  final int dim;

  @override
  bool operator ==(Object other) =>
      other is Backdrop &&
      other.kind == kind &&
      other.color == color &&
      other.drawing == drawing &&
      other.tint == tint &&
      other.moving == moving &&
      other.file == file &&
      other.dim == dim;

  @override
  int get hashCode =>
      Object.hash(kind, color, drawing, tint, moving, file, dim);
}

/// Il nome di un file, mai un percorso: ciò che arriva dalla rete non deve poter
/// indicare altre cartelle.
String? mediaName(Object? value) =>
    value is String && RegExp(r'^[a-z0-9-]+\.[a-z0-9]+$').hasMatch(value)
    ? value
    : null;

String? _text(Object? value) => value is String ? value : null;

T _choice<T extends Enum>(List<T> values, Object? name, T otherwise) =>
    values.asNameMap()[name] ?? otherwise;

int _number(Object? value, int otherwise, int least, int most) =>
    value is num ? value.round().clamp(least, most) : otherwise;

Color? _color(Object? value) {
  if (value is! String) return null;
  final match = RegExp(r'^#([0-9a-f]{6})$').firstMatch(value.toLowerCase());
  if (match == null) return null;
  return Color(0xFF000000 | int.parse(match[1]!, radix: 16));
}

String _hex(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
