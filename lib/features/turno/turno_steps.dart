import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../shared/header_back_button.dart';
import '../../shared/striped_header.dart';
import 'turno_page.dart';

/// Piezas comunes de los pasos de la nueva papeleta del turno (etapas 6.3
/// a 6.6, maqueta "Nuevas pantallas del turno"): cabecera negra con la
/// barra de 4 pasos y barra de abajo con el botón amarillo "Siguiente".

/// Cantidad de pasos de la nueva papeleta.
const int kSheetSteps = 4;

/// Centra el contenido con un ancho máximo (pantallas anchas).
class StepConstrained extends StatelessWidget {
  final Widget child;

  const StepConstrained({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: TurnoPage.maxContentWidth),
      child: child,
    ),
  );
}

/// Cabecera negra: "‹ [backLabel]" para volver, "PASO N DE 4 · …", el
/// título y la barra de 4 pasos con los hechos en amarillo.
class StepHeader extends StatelessWidget {
  final String backLabel;
  final String eyebrow;
  final String title;

  /// En lugar del título, si hay (el marcador del paso Partido). [title]
  /// queda como lo que anuncia el lector de pantalla.
  final Widget? titleWidget;

  /// Paso actual, de 1 a [kSheetSteps].
  final int step;
  final VoidCallback onBack;

  const StepHeader({
    super.key,
    required this.backLabel,
    required this.eyebrow,
    required this.title,
    required this.step,
    required this.onBack,
    this.titleWidget,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    return StripedHeader(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md + top,
        AppSpacing.xl,
        AppSpacing.lg,
      ),
      child: StepConstrained(
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  HeaderBackButton(label: 'Volver a $backLabel', onTap: onBack),
                  Flexible(
                    child: ExcludeSemantics(
                      child: Text(
                        backLabel,
                        style: AppText.titularesCount(
                          context,
                        ).copyWith(color: c.onHeader),
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      eyebrow,
                      key: const ValueKey('paso-eyebrow'),
                      style: AppText.titularesEyebrow(context),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    titleWidget ??
                        Semantics(
                          header: true,
                          child: Text(
                            title,
                            style: AppText.titularesTitle(context),
                          ),
                        ),
                    const SizedBox(height: AppSpacing.sm),
                    ExcludeSemantics(
                      child: Row(
                        children: [
                          for (var i = 0; i < kSheetSteps; i++) ...[
                            if (i > 0) const SizedBox(width: AppSpacing.tight),
                            Expanded(
                              child: Container(
                                height: AppSizes.lineupStepBar,
                                decoration: BoxDecoration(
                                  color: i < step ? c.brand : c.headerLine,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.progressBar,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Barra de abajo con el botón amarillo "Siguiente: …" (60 de alto) y, si
/// hay, un aviso encima ("Faltan 4 firmas. …").
class StepFooter extends StatelessWidget {
  final String label;
  final VoidCallback onNext;
  final String? notice;

  const StepFooter({
    super.key,
    required this.label,
    required this.onNext,
    this.notice,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final notice = this.notice;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.background,
        border: Border(
          top: BorderSide(color: c.border, width: AppSizes.cardBorder),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screen,
          notice == null ? AppSpacing.md : AppSpacing.gap,
          AppSpacing.screen,
          AppSpacing.xl + bottom,
        ),
        child: StepConstrained(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (notice != null) ...[
                Text(
                  notice,
                  key: const ValueKey('paso-aviso-pie'),
                  style: AppText.stepFooterNotice(context),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              FilledButton(
                key: const ValueKey('paso-siguiente'),
                onPressed: onNext,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(AppSizes.lineupNextButton),
                  backgroundColor: c.brand,
                  foregroundColor: c.onBrand,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: AppText.titularesNext(context),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Icon(Icons.chevron_right_rounded, color: c.onBrand),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Nombre de un equipo junto a un marcador (Partido, Cierre): corta entre palabras, nunca a mitad de
/// una. Si la palabra más larga no cabe, achica la letra lo justo.
class TeamName extends StatelessWidget {
  final String name;
  final TextStyle style;
  final TextAlign align;

  const TeamName(
    this.name, {
    super.key,
    required this.style,
    this.align = TextAlign.start,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final style = DefaultTextStyle.of(context).style.merge(this.style);
      final scaler = MediaQuery.textScalerOf(context);
      var widest = 0.0;
      for (final word in name.split(' ')) {
        final painter = TextPainter(
          text: TextSpan(text: word, style: style),
          textDirection: Directionality.of(context),
          textScaler: scaler,
          maxLines: 1,
        )..layout();
        if (painter.width > widest) widest = painter.width;
        painter.dispose();
      }
      final fits = widest <= constraints.maxWidth || widest == 0;
      final size = style.fontSize!;
      return Text(
        name,
        textAlign: align,
        maxLines: 3,
        style: fits
            ? style
            : style.copyWith(
                fontSize: size * constraints.maxWidth / widest * 0.98,
              ),
      );
    },
  );
}
