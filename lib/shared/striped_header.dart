import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Cabecera negra con franjas diagonales amarillas muy suaves (marca Liga
/// SUR): `repeating-linear-gradient(135deg, rgba(255,199,0,.06) 14px, …)`.
///
/// Abajo lleva la línea del tema ([AppColors.headerEdge]): transparente en
/// claro (como el mockup) y gris en oscuro, para que la cabecera se
/// distinga del fondo. Se dibuja por dentro, así no cambia las medidas.
class StripedHeader extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Sin la línea inferior: cuando debajo sigue el mismo negro (el ingreso,
  /// cuyo fondo es el de la cabecera) no hay borde que marcar.
  final bool bottomEdge;

  const StripedHeader({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(20, 16, 20, 20),
    this.bottomEdge = true,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return CustomPaint(
      painter: _StripesPainter(
        background: c.header,
        stripe: c.brand.withValues(alpha: 0.06),
        edge: bottomEdge ? c.headerEdge : null,
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: c.onHeader),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class _StripesPainter extends CustomPainter {
  final Color background;
  final Color stripe;

  /// Línea inferior; `null` o transparente, sin línea.
  final Color? edge;

  const _StripesPainter({
    required this.background,
    required this.stripe,
    required this.edge,
  });

  static const double band = 14;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    final paint = Paint()
      ..color = stripe
      ..strokeWidth = band
      ..style = PaintingStyle.stroke;

    // `repeating-linear-gradient(135deg, …)`: el degradado avanza hacia
    // abajo a la derecha, así que las franjas suben hacia la derecha ("/").
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final step = band * 2 * 1.4142;
    for (double x = 0; x < size.width + size.height; x += step) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x - size.height, size.height),
        paint,
      );
    }
    canvas.restore();

    final edge = this.edge;
    if (edge != null && edge.a > 0) {
      const width = AppSizes.cardBorder;
      canvas.drawRect(
        Rect.fromLTWH(0, size.height - width, size.width, width),
        Paint()..color = edge,
      );
    }
  }

  @override
  bool shouldRepaint(_StripesPainter old) =>
      old.background != background ||
      old.stripe != stripe ||
      old.edge != edge;
}
