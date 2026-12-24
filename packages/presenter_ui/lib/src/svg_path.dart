import 'dart:ui';

import 'package:path_parsing/path_parsing.dart';

final _cache = <String, Path>{};

/// Trasforma un tracciato SVG in un [Path]. I tracciati sono costanti, quindi
/// ognuno si legge una volta sola.
Path svgPath(String data) => _cache.putIfAbsent(data, () {
  final proxy = _PathProxy();
  writeSvgPathDataToPath(data, proxy);
  return proxy.path;
});

class _PathProxy extends PathProxy {
  final path = Path();

  @override
  void moveTo(double x, double y) => path.moveTo(x, y);

  @override
  void lineTo(double x, double y) => path.lineTo(x, y);

  @override
  void cubicTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) => path.cubicTo(x1, y1, x2, y2, x3, y3);

  @override
  void close() => path.close();
}
