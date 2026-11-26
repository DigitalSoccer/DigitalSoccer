import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'dashed_box.dart';

/// Aviso vacío del mockup: caja blanca con borde punteado, ícono en un
/// círculo amarillo suave, título y texto ("Aún no hay tabla para esta
/// serie"). Lo usan Clasificación y Equipos (búsqueda sin resultados).
class EmptyNotice extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? body;

  /// Margen superior: el del mockup para los avisos de pantalla
  /// (`margin-top: 40px`) o el que pida la sección que lo contiene.
  final double top;

  const EmptyNotice({
    super.key,
    required this.icon,
    required this.title,
    this.body,
    this.top = AppSpacing.emptyTop,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: DashedBox(
        color: c.surface,
        borderColor: c.borderStrong,
        radius: AppRadius.lg,
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xxl, vertical: AppSpacing.xxxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: AppSizes.emptyCircle,
                height: AppSizes.emptyCircle,
                decoration:
                    BoxDecoration(color: c.brandSoft, shape: BoxShape.circle),
                child: Icon(icon, size: AppSizes.emptyIcon, color: c.text),
              ),
            ),
            const SizedBox(height: AppSpacing.card),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppText.emptyTitle(context),
            ),
            if (body case final body?) ...[
              const SizedBox(height: AppSpacing.tight),
              Text(
                body,
                textAlign: TextAlign.center,
                style: AppText.emptyBody(context),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
