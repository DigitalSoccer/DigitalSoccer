import 'package:flutter/widgets.dart';

/// Tick del mockup (`<path d="M5 12l5 5 9-10">` en un `viewBox` de 24, con
/// puntas y uniones redondeadas). Los íconos de Material tienen el trazo
/// más fino, así que se dibuja. [strokeWidth] va en unidades del `viewBox`
/// (3,2 en los beneficios de Suscripción, 3 en "Suscripción activa"), como
/// el `stroke-width` del SVG, y se escala con [size].
class CheckMark extends StatelessWidget {
  final double size;
  final double strokeWidth;
  final Color color;

  const CheckMark({
    super.key,
    required this.size,
    required this.strokeWidth,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: CheckMarkPainter(strokeWidth: strokeWidth, color: color),
        ),
      );
}

/// Pinta el tick de [CheckMark].
class CheckMarkPainter extends CustomPainter {
  final double strokeWidth;
  final Color color;

  const CheckMarkPainter({required this.strokeWidth, required this.color});

  /// Lado del `viewBox` del SVG.
  static const double viewBox = 24;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / viewBox, size.height / viewBox);
    final path = Path()
      ..moveTo(5, 12)
      ..lineTo(10, 17)
      ..lineTo(19, 7);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(CheckMarkPainter old) =>
      old.strokeWidth != strokeWidth || old.color != color;
}
