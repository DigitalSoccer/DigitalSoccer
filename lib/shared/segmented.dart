import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Selector segmentado del mockup ("Ver la app como", equipos de la
/// papeleta): pista gris y la opción elegida invertida.
class SegmentedChoice<T> extends StatelessWidget {
  final List<(T, String)> options;

  /// `null` = ninguna elegida.
  final T? selected;
  final ValueChanged<T> onSelected;

  /// Radios de la pista y de cada opción: los de "Ver la app como" (16 y
  /// 12) por omisión; las pestañas de equipo de la papeleta usan 14 y 11.
  final double trackRadius;
  final double optionRadius;

  /// Achica el texto que no cabe en vez de cortarlo con "…" (pestañas de
  /// Firmas, donde la cuenta "· 3 de 12" va al final y no se puede perder).
  final bool scaleDown;

  const SegmentedChoice({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.trackRadius = AppRadius.segmentedTrack,
    this.optionRadius = AppRadius.segmentedOption,
    this.scaleDown = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: c.surfaceMuted,
        borderRadius: BorderRadius.circular(trackRadius),
      ),
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.xs),
            Expanded(child: _option(context, options[i])),
          ],
        ],
      ),
    );
  }

  Widget _option(BuildContext context, (T, String) option) {
    final c = context.colors;
    final active = option.$1 == selected;
    final radius = BorderRadius.circular(optionRadius);

    return Semantics(
      button: true,
      selected: active,
      child: Material(
        color: active ? c.inverse : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: () => onSelected(option.$1),
          child: Container(
            constraints: const BoxConstraints(minHeight: AppSizes.touchTarget),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: _fit(
              Text(
                option.$2,
                maxLines: 1,
                overflow: scaleDown ? null : TextOverflow.ellipsis,
                // Los mockups ("Más" y "Papeleta") dibujan la opción no
                // elegida en `#3B3A37`.
                style: AppText.segmentedOption(
                  context,
                  color: active ? c.onInverse : c.textSoft,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _fit(Widget text) =>
      scaleDown ? FittedBox(fit: BoxFit.scaleDown, child: text) : text;
}
