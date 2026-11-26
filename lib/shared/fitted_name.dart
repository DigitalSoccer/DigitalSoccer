import 'package:flutter/widgets.dart';

/// Lo más que se achica un nombre de club que no cabe: 70 % de su tamaño.
/// Se mide con la escala de letra del teléfono, así que con letra grande el
/// mínimo también crece.
const double kMinNameScale = 0.7;

/// Tamaño de letra (antes de la escala del teléfono) para que ninguna
/// palabra de [name] se corte a la mitad en [width]: el de [style] si cabe;
/// si la palabra más larga ("Ferrobadminton") no cabe, lo justo para que
/// quepa, sin bajar de [minScale]. Si ni así cabe, la palabra se parte.
double fittedNameSize(
  String name,
  TextStyle style,
  TextScaler scaler,
  double width, {
  double minScale = kMinNameScale,
}) {
  double widest(double size) {
    var max = 0.0;
    for (final word in name.split(' ')) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: style.copyWith(fontSize: size)),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      if (painter.width > max) max = painter.width;
      painter.dispose();
    }
    return max;
  }

  final full = style.fontSize ?? 14;
  final atFull = widest(full);
  if (atFull <= width) return full;
  // Estimación proporcional; el espaciado entre letras no se achica con la
  // letra, así que se baja de a medio punto hasta que quepa.
  final min = full * minScale;
  var size = (full * width / atFull).floorToDouble();
  while (size > min && widest(size) > width) {
    size -= 0.5;
  }
  return size < min ? min : size;
}
