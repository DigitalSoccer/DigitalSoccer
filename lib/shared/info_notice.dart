import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Aviso amarillo del mockup "Turno" (`padding: 12px 14px; border-radius:
/// 14px`): ícono de aviso y el texto. Lo usan "Papeletas de la fecha" (aviso
/// final y turno fuera de turno) y la papeleta digital (goles que no suman
/// el marcador).
class InfoNotice extends StatelessWidget {
  final String text;

  const InfoNotice({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.card,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: c.brandSoft,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.only(top: AppSizes.infoNoticeIconTop),
              child: Icon(
                Icons.error_outline_rounded,
                size: AppSizes.infoNoticeIcon,
                color: c.text,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text(text, style: AppText.infoNotice(context))),
        ],
      ),
    );
  }
}
