import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Flecha "volver" de 44×44 sobre la cabecera negra (detalle del partido,
/// detalle del equipo) o, con [color], sobre la blanca ("Noticias y
/// anuncios"). [label] es lo que anuncia el lector de pantalla ("Volver a
/// partidos", "Volver a equipos").
class HeaderBackButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  /// Color de la flecha; por omisión, el del texto sobre la cabecera negra.
  final Color? color;

  const HeaderBackButton({
    super.key,
    required this.label,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      button: true,
      label: label,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: AppSizes.touchTarget,
            height: AppSizes.touchTarget,
            child: Icon(
              Icons.chevron_left_rounded,
              size: AppSizes.backIcon,
              color: color ?? c.onHeader,
            ),
          ),
        ),
      ),
    );
  }
}
