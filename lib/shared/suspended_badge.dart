import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Píldora negra con "Suspendido" en amarillo (mockup "Club"). La usan el
/// plantel del detalle del equipo y la alineación de la papeleta digital.
/// Cada fila anuncia "Suspendido" al lector de pantalla en su etiqueta.
class SuspendedBadge extends StatelessWidget {
  const SuspendedBadge({super.key});

  static const String label = 'Suspendido';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.badgeX,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: c.blackCard,
        // Por fuera y solo en oscuro: en claro mide el `padding: 4px 9px`
        // del mockup.
        border: AppBorders.blackCard(context),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.block_rounded, size: AppSizes.badgeIcon, color: c.brand),
          const SizedBox(width: AppSpacing.badgeGap),
          Text(label, maxLines: 1, style: AppText.badge(context)),
        ],
      ),
    );
  }
}
