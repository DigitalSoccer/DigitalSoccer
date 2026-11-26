import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Contorno de foco del mockup (`outline: 2px solid; outline-offset: 1px`):
/// mientras [focusNode] tiene el foco, dibuja un contorno del color del
/// texto por fuera del campo, sin moverlo ni cambiar su borde.
class FocusOutline extends StatelessWidget {
  final FocusNode focusNode;

  /// Radio del borde del campo; el contorno lo sigue por fuera.
  final double radius;
  final Widget child;

  const FocusOutline({
    super.key,
    required this.focusNode,
    required this.radius,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final color = context.colors.text;
    return ListenableBuilder(
      listenable: focusNode,
      builder: (context, child) => CustomPaint(
        foregroundPainter: focusNode.hasFocus
            ? FocusOutlinePainter(color: color, radius: radius)
            : null,
        child: child,
      ),
      child: child,
    );
  }
}

/// Pinta el contorno de [FocusOutline] fuera de los límites del campo.
class FocusOutlinePainter extends CustomPainter {
  final Color color;
  final double radius;

  const FocusOutlinePainter({required this.color, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    // Centro del trazo: a la distancia del contorno más la mitad del ancho.
    const inflate = AppSizes.focusOutlineOffset + AppSizes.focusOutline / 2;
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).inflate(inflate),
      Radius.circular(radius + inflate),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = AppSizes.focusOutline,
    );
  }

  @override
  bool shouldRepaint(FocusOutlinePainter old) =>
      old.color != color || old.radius != radius;
}
