import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Botón redondo de 44 con borde (buscar equipo, fecha anterior y
/// siguiente).
class RoundIconButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  /// El glifo de Material es más chico que el SVG del mockup: las flechas
  /// van a 24 para verse del mismo tamaño que el buscador a 20.
  final double iconSize;

  const RoundIconButton({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.iconSize = 24,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      // La acción de toque va aquí: `excludeSemantics` descarta la del hijo.
      onTap: onTap,
      child: Material(
        color: c.surface,
        shape: CircleBorder(side: BorderSide(color: c.borderStrong)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: AppSizes.touchTarget,
            height: AppSizes.touchTarget,
            child: Icon(
              icon,
              size: iconSize,
              color: enabled ? c.text : c.textFaint,
            ),
          ),
        ),
      ),
    );
  }
}
