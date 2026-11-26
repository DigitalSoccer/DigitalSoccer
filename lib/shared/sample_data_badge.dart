import 'package:flutter/material.dart';

import '../core/config.dart';
import '../core/theme.dart';

/// Etiqueta visible "Datos de ejemplo" sobre toda la app mientras se usen los
/// datos de muestra. Se apaga con [kUsingSampleData].
///
/// Para no tapar los títulos de las cabeceras (con "Volver" el título queda
/// arriba a la izquierda y llega al centro), la etiqueta tiene su propia
/// franja: se suma a la zona segura superior (`MediaQuery.padding.top`),
/// que todas las cabeceras ya respetan. Así las cabeceras crecen hacia
/// arriba, su fondo pasa por detrás de la etiqueta y nada se superpone. Al
/// apagar la bandera la franja desaparece y las pantallas quedan con las
/// medidas del mockup.
class SampleDataBadge extends StatelessWidget {
  final Widget child;

  /// Para pruebas: fuerza el estado de la bandera.
  final bool? enabled;

  const SampleDataBadge({super.key, required this.child, this.enabled});

  static const String label = 'Datos de ejemplo';

  /// Alto de la franja que se reserva: la píldora (con la letra del
  /// usuario) y su margen arriba y abajo.
  static double stripHeight(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: AppText.sampleBadge(context)),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final height = painter.height;
    painter.dispose();
    return height + 2 * AppSpacing.sampleBadgeY + 2 * AppSpacing.sampleBadgeMargin;
  }

  @override
  Widget build(BuildContext context) {
    if (!(enabled ?? kUsingSampleData)) return child;
    final c = context.colors;
    final media = MediaQuery.of(context);
    final top = media.padding.top;
    final strip = stripHeight(context);

    return Stack(
      children: [
        MediaQuery(
          data: media.copyWith(
            padding: media.padding.copyWith(top: top + strip),
            viewPadding:
                media.viewPadding.copyWith(top: media.viewPadding.top + strip),
          ),
          child: child,
        ),
        // Arriba al centro, dentro de su franja, sin bloquear toques.
        Positioned(
          left: 0,
          right: 0,
          top: top + AppSpacing.sampleBadgeMargin,
          child: IgnorePointer(
            child: Center(
              child: Container(
                key: const ValueKey('datos-de-ejemplo'),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sampleBadgeX,
                  vertical: AppSpacing.sampleBadgeY,
                ),
                decoration: BoxDecoration(
                  color: c.inverse.withValues(alpha: AppOpacity.sampleBadge),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  style: AppText.sampleBadge(context),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
