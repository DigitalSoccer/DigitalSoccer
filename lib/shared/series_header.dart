import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/league_data.dart';
import 'pill_chips.dart';
import 'round_icon_button.dart';

/// Cabecera fija blanca de Partidos y Clasificación: título (y subtítulo),
/// botón "Buscar equipo" y chips de serie.
class SeriesHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Serie> series;

  /// `null` si la liga aún no tiene series (no se muestran chips).
  final Serie? selected;
  final ValueChanged<String> onSelect;
  final VoidCallback onSearch;

  /// Ancho máximo del contenido en pantallas anchas.
  final double maxWidth;

  const SeriesHeader({
    super.key,
    required this.title,
    this.subtitle,
    required this.series,
    required this.selected,
    required this.onSelect,
    required this.onSearch,
    required this.maxWidth,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    final selected = this.selected;
    final subtitle = this.subtitle;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      child: Padding(
        padding: EdgeInsets.only(top: AppSpacing.lg + top, bottom: AppSpacing.md),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Una palabra: con letra grande en pantallas
                            // angostas se achica en vez de partirse.
                            Semantics(
                              header: true,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: AlignmentDirectional.centerStart,
                                child: Text(
                                  title,
                                  maxLines: 1,
                                  style: AppText.headerTitle(context),
                                ),
                              ),
                            ),
                            if (subtitle != null) ...[
                              const SizedBox(height: AppSpacing.hairline),
                              Text(subtitle, style: AppText.muted(context)),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      RoundIconButton(
                        icon: Icons.search_rounded,
                        label: 'Buscar equipo',
                        iconSize: 20,
                        onTap: onSearch,
                      ),
                    ],
                  ),
                ),
                if (selected != null) ...[
                  const SizedBox(height: AppSpacing.gap),
                  PillChips(
                    options: [for (final s in series) s.name],
                    selected: selected.name,
                    onSelected: (name) =>
                        onSelect(series.firstWhere((s) => s.name == name).id),
                    padding: const EdgeInsets.fromLTRB(
                        AppSpacing.xl, 0, AppSpacing.xl, AppSpacing.hairline),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Buscar equipo" de las cabeceras con chips de serie.
/// TODO(decisión): el mockup dibuja el botón pero no la búsqueda; por ahora
/// solo avisa.
void announceTeamSearch(BuildContext context) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      const SnackBar(
        content: Text('La búsqueda de equipos estará disponible pronto.'),
      ),
    );
}
