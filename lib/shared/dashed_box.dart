import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Caja con fondo y borde punteado (`border: 1px dashed`), como los avisos
/// vacíos del mockup. [strokeWidth] para otro grosor (la caja del medio de
/// pago de Suscripción: `1.5px dashed`).
class DashedBox extends StatelessWidget {
  final Color color;
  final Color borderColor;
  final double radius;
  final EdgeInsetsGeometry padding;
  final double strokeWidth;
  final Widget child;

  const DashedBox({
    super.key,
    required this.color,
    required this.borderColor,
    required this.radius,
    required this.padding,
    this.strokeWidth = AppSizes.cardBorder,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedRRectPainter(
        fill: color,
        stroke: borderColor,
        radius: radius,
        strokeWidth: strokeWidth,
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  final Color fill;
  final Color stroke;
  final double radius;
  final double strokeWidth;

  _DashedRRectPainter({
    required this.fill,
    required this.stroke,
    required this.radius,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // El trazo va por dentro del borde, como `border` en CSS.
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(strokeWidth / 2),
      Radius.circular(radius),
    );
    canvas.drawRRect(rrect, Paint()..color = fill);

    final paint = Paint()
      ..color = stroke
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    for (final PathMetric metric in (Path()..addRRect(rrect)).computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(
          metric.extractPath(distance, distance + AppSizes.dash),
          paint,
        );
        distance += AppSizes.dash + AppSizes.dashGap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRectPainter old) =>
      old.fill != fill ||
      old.stroke != stroke ||
      old.radius != radius ||
      old.strokeWidth != strokeWidth;
}
