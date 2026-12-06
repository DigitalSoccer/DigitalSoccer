import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/league_data.dart';
import '../../data/league_scope.dart';
import '../../data/match_sheet_store.dart';
import '../../data/models/match_sheet.dart';
import '../../shared/header_back_button.dart';
import '../../shared/search_field.dart';
import '../../shared/segmented.dart';
import '../../shared/striped_header.dart';
import '../../shared/text_search.dart';
import 'turno_page.dart';

/// Etapa 6.3: paso 1 de 4 de la nueva papeleta, "Titulares y suplentes"
/// (maqueta "Nuevas pantallas del turno"). Con los carnets en la mano, el
/// turno marca a cada jugador del plantel como Titular o Suplente, un
/// equipo por pestaña.
///
/// Pensada para adultos mayores: letra y botones grandes, un toque por
/// jugador, y los avisos en frase completa. Tocar de nuevo el botón
/// marcado deja al jugador sin marcar ("marcó a quien no vino").
///
/// Cada toque se guarda al instante en el teléfono ([MatchSheetStore]);
/// las reglas (11 titulares como máximo, no quitar a quien ya firmó, etc.)
/// son las de [MatchSheet.setRole], que avisa con [ScoresheetRejected].
class TitularesPage extends StatefulWidget {
  final String matchId;

  const TitularesPage({super.key, required this.matchId});

  static const String title = 'Titulares y suplentes';
  static const String backLabel = 'Partidos';
  static const String intro =
      'Con los carnets en la mano, marca a cada jugador como Titular o '
      'Suplente.';
  static const String starterLabel = 'Titular';
  static const String substituteLabel = 'Suplente';
  static const String searchHint = 'Buscar por nombre o número';
  static const String suspendedLabel = 'Suspendido en esta fecha';
  static const String nextLabel = 'Siguiente: Firmas';
  static const String noResults = 'Ningún jugador coincide con la búsqueda.';
  static const String emptyRoster =
      'Este club no tiene plantel inscrito en la serie. Anótalo en el '
      'informe del partido.';

  /// "PASO 1 DE 4 · A. PRAT – U.L. CARRERA".
  static String eyebrow(String home, String away) =>
      'PASO 1 DE 4 · ${home.toUpperCase()} – ${away.toUpperCase()}';

  static String startersCount(int n) =>
      'Titulares $n de ${MatchSheet.maxStarters}';

  static String substitutesCount(int n) => 'Suplentes $n';

  /// Aviso bajo los contadores cuando faltan titulares en el equipo de la
  /// pestaña: se puede seguir igual (caso "menos de 11" del plan).
  /// `null` si ya están los 11.
  static String? startersNotice(String club, int starters) {
    final missing = MatchSheet.maxStarters - starters;
    if (missing <= 0) return null;
    final base = missing == 1
        ? 'Falta 1 titular en $club.'
        : 'Faltan $missing titulares en $club.';
    // TODO(asociación): mínimo del reglamento y "Partido no jugado"
    // (etapa 6.6). Por ahora solo se avisa.
    if (starters < MatchSheet.minPlayers) {
      return '$base Con menos de ${MatchSheet.minPlayers} el partido no se '
          'puede jugar.';
    }
    return '$base Puedes seguir igual.';
  }

  @override
  State<TitularesPage> createState() => _TitularesPageState();
}

class _TitularesPageState extends State<TitularesPage> {
  Side _side = Side.home;
  final _search = TextEditingController();
  final _searchFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  MatchSheet _sheet(MatchSheetStore? store) =>
      store?.sheetOf(widget.matchId) ?? MatchSheet(matchId: widget.matchId);

  /// Toca "Titular" o "Suplente": marca, cambia o (si ya estaba así)
  /// desmarca. Si la regla no lo deja, avisa con la frase del modelo.
  void _toggle(MatchSheetStore? store, String playerId, LineupRole role) {
    final sheet = _sheet(store);
    final current = sheet.entryOf(playerId)?.role;
    try {
      final next = sheet.setRole(
        playerId,
        _side,
        current == role ? null : role,
        at: DateTime.now(),
      );
      if (!identical(next, sheet)) store?.save(next);
    } on ScoresheetRejected catch (e) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  void _close() => Navigator.of(context).maybePop();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final data = LeagueScope.of(context);
    final store = MatchSheetScope.maybeOf(context);
    final sheet = _sheet(store);
    final match = data.match(widget.matchId);
    final homeId = match?.homeId ?? '';
    final awayId = match?.awayId ?? '';
    final homeName = data.club(homeId)?.name ?? homeId;
    final awayName = data.club(awayId)?.name ?? awayId;
    final clubId = _side == Side.home ? homeId : awayId;
    final clubName = _side == Side.home ? homeName : awayName;

    return Scaffold(
      backgroundColor: c.background,
      body: Column(
        children: [
          _Header(
            eyebrow: TitularesPage.eyebrow(homeName, awayName),
            onBack: _close,
          ),
          Expanded(
            child: ListView(
              key: const ValueKey('titulares-lista'),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.md,
                AppSpacing.screen,
                AppSpacing.lg,
              ),
              children: [
                _Constrained(
                  child: _body(
                    context,
                    data,
                    match,
                    sheet,
                    store,
                    clubId,
                    clubName,
                    homeName,
                    awayName,
                  ),
                ),
              ],
            ),
          ),
          _Footer(onNext: _close),
        ],
      ),
    );
  }

  Widget _body(
    BuildContext context,
    LeagueData data,
    Match? match,
    MatchSheet sheet,
    MatchSheetStore? store,
    String clubId,
    String clubName,
    String homeName,
    String awayName,
  ) {
    final roster = match == null
        ? const <Player>[]
        : data.squad(clubId, match.serieId);
    final suspended = data.suspendedForMatch(widget.matchId, clubId);
    final query = _search.text.trim();
    final shown = [
      for (final p in roster)
        if (query.isEmpty ||
            matchesSearch(p.name, query) ||
            '${p.number}' == query)
          p,
    ];
    final starters = sheet.startersOf(_side);
    final substitutes = sheet.lineupOf(_side, LineupRole.substitute).length;
    final full = starters >= MatchSheet.maxStarters;
    final notice = TitularesPage.startersNotice(clubName, starters);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(TitularesPage.intro, style: AppText.titularesIntro(context)),
        const SizedBox(height: AppSpacing.gap),
        SegmentedChoice<Side>(
          key: const ValueKey('titulares-equipos'),
          options: [(Side.home, homeName), (Side.away, awayName)],
          selected: _side,
          trackRadius: AppRadius.scoresheetTabs,
          optionRadius: AppRadius.scoresheetTab,
          onSelected: (side) => setState(() => _side = side),
        ),
        const SizedBox(height: AppSpacing.gap),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _CountBox(
                key: const ValueKey('titulares-contador'),
                text: TitularesPage.startersCount(starters),
                done: full,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _CountBox(
                key: const ValueKey('suplentes-contador'),
                text: TitularesPage.substitutesCount(substitutes),
                done: false,
              ),
            ),
          ],
        ),
        if (notice != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            notice,
            key: const ValueKey('titulares-aviso'),
            style: AppText.titularesNotice(context),
          ),
        ],
        const SizedBox(height: AppSpacing.gap),
        SearchField(
          controller: _search,
          focusNode: _searchFocus,
          hintText: TitularesPage.searchHint,
          fieldKey: const ValueKey('titulares-buscar'),
        ),
        const SizedBox(height: AppSpacing.gap),
        if (roster.isEmpty)
          Text(
            TitularesPage.emptyRoster,
            style: AppText.titularesIntro(context),
          )
        else if (shown.isEmpty)
          Text(TitularesPage.noResults, style: AppText.titularesIntro(context))
        else
          for (var i = 0; i < shown.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.sm),
            _PlayerRow(
              key: ValueKey('titular-${shown[i].id}'),
              player: shown[i],
              suspended: suspended.contains(shown[i].id),
              role: sheet.entryOf(shown[i].id)?.role,
              onRole: (role) => _toggle(store, shown[i].id, role),
            ),
          ],
      ],
    );
  }
}

/// Centra el contenido con un ancho máximo (pantallas anchas).
class _Constrained extends StatelessWidget {
  final Widget child;

  const _Constrained({required this.child});

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: TurnoPage.maxContentWidth),
      child: child,
    ),
  );
}

/// Cabecera negra: "Partidos" para volver, "PASO 1 DE 4 · …", el título y
/// la barra de 4 pasos con el primero en amarillo.
class _Header extends StatelessWidget {
  final String eyebrow;
  final VoidCallback onBack;

  const _Header({required this.eyebrow, required this.onBack});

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
      child: _Constrained(
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  HeaderBackButton(
                    label: 'Volver a ${TitularesPage.backLabel}',
                    onTap: onBack,
                  ),
                  Flexible(
                    child: ExcludeSemantics(
                      child: Text(
                        TitularesPage.backLabel,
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
                      key: const ValueKey('titulares-paso'),
                      style: AppText.titularesEyebrow(context),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Semantics(
                      header: true,
                      child: Text(
                        TitularesPage.title,
                        style: AppText.titularesTitle(context),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    ExcludeSemantics(
                      child: Row(
                        children: [
                          for (var i = 0; i < 4; i++) ...[
                            if (i > 0) const SizedBox(width: AppSpacing.tight),
                            Expanded(
                              child: Container(
                                height: AppSizes.lineupStepBar,
                                decoration: BoxDecoration(
                                  color: i == 0 ? c.brand : c.headerLine,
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

/// "Titulares 9 de 11" / "Suplentes 3". Verde cuando están los 11.
class _CountBox extends StatelessWidget {
  final String text;
  final bool done;

  const _CountBox({super.key, required this.text, required this.done});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: done ? c.okSoft : c.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: done ? c.ok : c.border,
          width: AppSizes.lineupBorder,
        ),
      ),
      child: Text(text, style: AppText.titularesCount(context)),
    );
  }
}

/// Fila de un jugador: nombre (y "Suspendido en esta fecha" en rojo) con
/// los botones grandes "Titular" y "Suplente".
class _PlayerRow extends StatelessWidget {
  final Player player;
  final bool suspended;
  final LineupRole? role;
  final ValueChanged<LineupRole> onRole;

  const _PlayerRow({
    super.key,
    required this.player,
    required this.suspended,
    required this.role,
    required this.onRole,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${player.number}. ${player.name}',
          style: AppText.titularesName(context),
        ),
        if (suspended)
          Text(
            TitularesPage.suspendedLabel,
            key: const ValueKey('titular-suspendido'),
            style: AppText.titularesSuspended(context),
          ),
      ],
    );
    Widget button(LineupRole r) => _RoleButton(
      label: r == LineupRole.starter
          ? TitularesPage.starterLabel
          : TitularesPage.substituteLabel,
      player: player.name,
      selected: role == r,
      onTap: () => onRole(r),
    );
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gap,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: suspended ? c.danger : c.border,
          width: AppSizes.lineupBorder,
        ),
      ),
      // En pantallas angostas (o con letra grande) los botones bajan a una
      // segunda línea en vez de apretar el nombre.
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(1);
          final narrow =
              constraints.maxWidth <
              (AppSizes.lineupRoleMinWidth * 2 + AppSpacing.sm) * scale +
                  AppSizes.lineupRoleMinWidth * 1.4;
          if (narrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                name,
                const SizedBox(height: AppSpacing.tight),
                Row(
                  children: [
                    Expanded(child: button(LineupRole.starter)),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(child: button(LineupRole.substitute)),
                  ],
                ),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: name),
              const SizedBox(width: AppSpacing.sm),
              button(LineupRole.starter),
              const SizedBox(width: AppSpacing.sm),
              button(LineupRole.substitute),
            ],
          );
        },
      ),
    );
  }
}

/// Botón "Titular" o "Suplente": negro con letra amarilla si está marcado.
class _RoleButton extends StatelessWidget {
  final String label;
  final String player;
  final bool selected;
  final VoidCallback onTap;

  const _RoleButton({
    required this.label,
    required this.player,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.sm);
    return Semantics(
      button: true,
      selected: selected,
      label: '$label: $player',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected ? c.inverse : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: c.inverse, width: AppSizes.lineupBorder),
        ),
        child: InkWell(
          key: ValueKey('rol-$label'),
          borderRadius: radius,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(
              minWidth: AppSizes.lineupRoleMinWidth,
              minHeight: AppSizes.lineupRoleButton,
            ),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: AppText.titularesRole(
                  context,
                  color: selected ? c.brand : c.text,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Barra de abajo con "Siguiente: Firmas" (amarillo, 60 de alto).
class _Footer extends StatelessWidget {
  final VoidCallback onNext;

  const _Footer({required this.onNext});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bottom = MediaQuery.paddingOf(context).bottom;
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
          AppSpacing.md,
          AppSpacing.screen,
          AppSpacing.xl + bottom,
        ),
        child: _Constrained(
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const ValueKey('titulares-siguiente'),
              // TODO(etapa 6.4): abrir "Firmas". Mientras tanto vuelve a
              // Partidos de la fecha, que ya muestra "Paso 2 de 4".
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
                      TitularesPage.nextLabel,
                      textAlign: TextAlign.center,
                      style: AppText.titularesNext(context),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Icon(Icons.chevron_right_rounded, color: c.onBrand),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
