import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Aviso de error de carga con "Reintentar": ícono de nube tachada, el
/// mensaje de la pantalla y el botón amarillo. El mockup no lo dibuja; es
/// el mismo en toda la app (carga de la liga, Partidos, Clasificación y
/// Noticias y anuncios).
/// TODO(decisión): diseño del error de carga (el mockup no lo tiene).
class ErrorNotice extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  /// Relleno alrededor del aviso: por omisión, el de los avisos dentro de
  /// una lista (arriba [AppSpacing.xxxl], a los lados [AppSpacing.xxl]).
  final EdgeInsetsGeometry padding;

  const ErrorNotice({
    super.key,
    required this.message,
    required this.onRetry,
    this.padding = const EdgeInsets.fromLTRB(
        AppSpacing.xxl, AppSpacing.xxxl, AppSpacing.xxl, 0),
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_rounded,
              size: AppSizes.noticeIcon, color: c.textMuted),
          const SizedBox(height: AppSpacing.md),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppText.errorMessage(context),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(onPressed: onRetry, child: const Text('Reintentar')),
        ],
      ),
    );
  }
}
