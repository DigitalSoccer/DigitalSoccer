import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Caja con fondo y borde punteado de 1 px (`border: 1px dashed`), como los
/// avisos vacíos del mockup.
class DashedBox extends StatelessWidget {
  final Color color;
  final Color borderColor;
  final double radius;
  final EdgeInsetsGeometry padding;
  final Widget child;

  const DashedBox({
    super.key,
    required this.color,
    required this.borderColor,
    required this.radius,
    required this.padding,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedRRectPainter(
        fill: color,
        stroke: borderColor,
        radius: radius,
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  final Color fill;
  final Color stroke;
  final double radius;

  _DashedRRectPainter({
    required this.fill,
    required this.stroke,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(0.5),
      Radius.circular(radius),
    );
    canvas.drawRRect(rrect, Paint()..color = fill);

    final paint = Paint()
      ..color = stroke
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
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
      old.fill != fill || old.stroke != stroke || old.radius != radius;
}
