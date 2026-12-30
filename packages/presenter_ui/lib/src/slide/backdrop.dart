import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../theme/colors.dart';
import '../wallpaper/wallpaper.dart';

/// Cosa si vede sul proiettore quando non si presenta nulla.
enum IdleKind {
  hills,
  stars,
  rays,
  arches,
  image,
  video,
  black,

  /// Niente, per una diretta: dietro c'è la telecamera.
  transparent,
}

@immutable
class IdleScreen {
  const IdleScreen({
    this.free = false,
    this.kind = IdleKind.hills,
    this.tint = Tint.graphite,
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
      kind: readChoice(IdleKind.values, json['kind'], usual.kind),
      tint: readChoice(Tint.values, json['tint'], usual.tint),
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
    IdleKind.transparent => Backdrop.none,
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

enum BackdropKind { none, color, drawing, image, video }

/// Uno sfondo già deciso. Due uguali sono lo stesso sfondo: passando da una slide
/// all'altra non riparte da capo.
@immutable
class Backdrop {
  const Backdrop._(
    this.kind, {
    this.color = const Color(0xFF000000),
    this.drawing = WallpaperKind.plain,
    this.tint = Tint.graphite,
    this.moving = false,
    this.file,
    this.dim = 0,
  });

  /// Trasparente: si vede ciò che c'è dietro alla slide.
  static const none = Backdrop._(BackdropKind.none, color: Color(0x00000000));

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

/// Da qui in giù, come si leggono i valori salvati: ciò che non si capisce, per
/// esempio di una versione più nuova, vale come quello solito.
T readChoice<T extends Enum>(List<T> values, Object? name, T otherwise) =>
    values.asNameMap()[name] ?? otherwise;

int readInt(Object? value, int otherwise, int least, int most) =>
    value is num && value.isFinite
    ? value.round().clamp(least, most)
    : otherwise;

double readDouble(Object? value, double otherwise, double least, double most) =>
    value is num && value.isFinite
    ? value.toDouble().clamp(least, most)
    : otherwise;

String readText(Object? value) => value is String ? value : '';

Color? readColor(Object? value) {
  if (value is! String) return null;
  final match = RegExp(r'^#([0-9a-f]{6})$').firstMatch(value.toLowerCase());
  if (match == null) return null;
  return Color(0xFF000000 | int.parse(match[1]!, radix: 16));
}

String colorHex(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
