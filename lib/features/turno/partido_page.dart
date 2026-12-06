import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/league_data.dart';
import '../../data/league_scope.dart';
import '../../data/match_sheet_store.dart';
import '../../data/models/match_sheet.dart';
import '../../shared/segmented.dart';
import 'turno_route.dart';
import 'turno_steps.dart';

/// Etapa 6.5: paso 3 de 4 de la nueva papeleta, "Partido" (maqueta
/// "Durante el partido"). El turno toca el número del jugador y elige qué
/// pasó: Gol, Amarilla, Roja o Cambio (y Gol en contra). El marcador NO se
/// escribe: sale de los goles anotados ([MatchSheet.score]).
///
/// Solo se ven los números de quienes están en cancha: un expulsado o
/// quien salió en un cambio no aparecen. Justo después de anotar sale
/// "Deshacer"; para algo anotado antes está el "Registro del partido"
/// ([RegistroPage]), donde cada hecho se cambia de jugador o se quita.
class PartidoPage extends StatefulWidget {
  final String matchId;

  const PartidoPage({super.key, required this.matchId});

  static const String title = 'Partido';
  static const String eyebrow = 'PASO 3 DE 4 · PARTIDO';
  static const String backLabel = 'Firmas';
  static const String hint = 'Toca el número del jugador y elige qué pasó.';
  static const String goalLabel = 'Gol';
  static const String yellowLabel = 'Amarilla';
  static const String redLabel = 'Roja';
  static const String subLabel = 'Cambio';
  static const String ownGoalLabel = 'Gol en contra';
  static const String undoLabel = 'Deshacer';
  static const String whoInLabel = '¿Quién entra?';
  static const String noSubs =
      'No hay suplentes que hayan firmado. Un atrasado puede firmar en '
      'Firmas.';
  static const String cancelLabel = 'Cancelar';
  static const String registerLabel = 'Registro del partido';
  static const String nextLabel = 'Terminó el partido: cerrar';
  static const String emptyField = 'No hay jugadores en cancha en este equipo.';

  /// "Gol de A. Prat sin saber quién".
  static String unknownGoalLabel(String club) => 'Gol de $club sin saber quién';

  /// "N° 9 · Luis Contreras M.".
  static String selected(int? shirt, String name) =>
      shirt == null ? name : 'N° $shirt · $name';

  /// Lo que se anotó, en palabras, para el aviso con "Deshacer".
  static String toast(
    MatchFact f, {
    int? shirt,
    int? shirtIn,
    String? club,
    String? rival,
    bool secondYellow = false,
  }) {
    final n = shirt == null ? 'jugador' : 'N° $shirt';
    return switch (f.kind) {
      FactKind.goal => 'Gol del $n anotado',
      FactKind.ownGoal => 'Gol en contra del $n: suma a ${rival ?? 'el rival'}',
      FactKind.unknownGoal =>
        'Gol de ${club ?? 'el equipo'} anotado sin jugador',
      FactKind.yellow =>
        secondYellow
            ? 'Segunda amarilla al $n: queda expulsado'
            : 'Amarilla al $n',
      FactKind.red => 'Roja al $n',
      FactKind.substitution =>
        'Cambio: sale el $n, entra el ${shirtIn == null ? 'suplente' : 'N° $shirtIn'}',
    };
  }

  @override
  State<PartidoPage> createState() => _PartidoPageState();
}

/// Número de camiseta del día; si no firmó, el de su inscripción.
int? shirtOf(LineupEntry? e, LeagueData data) =>
    e?.shirt ??
    data.players.where((p) => p.id == e?.playerId).firstOrNull?.number;

class _PartidoPageState extends State<PartidoPage> {
  Side _side = Side.home;
  String? _selected;

  /// Eligiendo quién entra (tras tocar "Cambio").
  var _pickingSub = false;

  /// Aviso tras anotar y el hecho que "Deshacer" quita.
  String? _toast;
  int? _lastFactId;

  MatchSheetStore? get _store => MatchSheetScope.maybeOf(context);

  MatchSheet _sheet() =>
      _store?.sheetOf(widget.matchId) ?? MatchSheet(matchId: widget.matchId);

  void _show(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  void _select(String? playerId) => setState(() {
    _selected = playerId;
    _pickingSub = false;
    _toast = null;
    _lastFactId = null;
  });

  void _add(FactKind kind, {String? playerId, String? playerInId}) {
    final data = LeagueScope.of(context);
    final sheet = _sheet();
    final secondYellow =
        kind == FactKind.yellow &&
        playerId != null &&
        sheet.yellowsOf(playerId) == 1;
    try {
      final next = sheet.addFact(
        kind,
        _side,
        playerId: playerId,
        playerInId: playerInId,
        at: DateTime.now(),
      );
      _store?.save(next);
      final fact = next.facts.last;
      final match = data.match(widget.matchId);
      String club(Side s) {
        final id = s == Side.home ? match?.homeId : match?.awayId;
        return data.club(id)?.name ?? id ?? '';
      }

      setState(() {
        _selected = null;
        _pickingSub = false;
        _lastFactId = fact.id;
        _toast = PartidoPage.toast(
          fact,
          shirt: playerId == null
              ? null
              : shirtOf(next.entryOf(playerId), data),
          shirtIn: playerInId == null
              ? null
              : shirtOf(next.entryOf(playerInId), data),
          club: club(_side),
          rival: club(_side.other),
          secondYellow: secondYellow,
        );
      });
    } on ScoresheetRejected catch (e) {
      _show(e.message);
    }
  }

  void _undo() {
    final id = _lastFactId;
    if (id == null) return;
    try {
      _store?.save(_sheet().removeFact(id, at: DateTime.now()));
    } on ScoresheetRejected catch (e) {
      _show(e.message);
    }
    setState(() {
      _toast = null;
      _lastFactId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final data = LeagueScope.of(context);
    final sheet = _sheet();
    final match = data.match(widget.matchId);
    final homeId = match?.homeId ?? '';
    final awayId = match?.awayId ?? '';
    final homeName = data.club(homeId)?.name ?? homeId;
    final awayName = data.club(awayId)?.name ?? awayId;
    final clubName = _side == Side.home ? homeName : awayName;
    final names = {for (final p in data.players) p.id: p.name};
    final score = sheet.score;
    final onField = sheet.onField;

    // En cancha, en el orden de la papeleta, por número.
    final players =
        [
          for (final e in sheet.lineupOf(_side))
            if (onField.contains(e.playerId)) e,
        ]..sort(
          (a, b) =>
              (shirtOf(a, data) ?? 999).compareTo(shirtOf(b, data) ?? 999),
        );
    final selected = _selected == null ? null : sheet.entryOf(_selected!);
    final review = sheet.factsToReview;

    return Scaffold(
      backgroundColor: c.background,
      body: Column(
        children: [
          StepHeader(
            backLabel: PartidoPage.backLabel,
            eyebrow: PartidoPage.eyebrow,
            title: PartidoPage.title,
            step: 3,
            onBack: () => Navigator.of(context).maybePop(),
            titleWidget: _Score(
              home: homeName,
              away: awayName,
              homeGoals: score.home,
              awayGoals: score.away,
            ),
          ),
          Expanded(
            child: ListView(
              key: const ValueKey('partido-lista'),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.md,
                AppSpacing.screen,
                AppSpacing.lg,
              ),
              children: [
                StepConstrained(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SegmentedChoice<Side>(
                        key: const ValueKey('partido-equipos'),
                        options: [(Side.home, homeName), (Side.away, awayName)],
                        selected: _side,
                        trackRadius: AppRadius.scoresheetTabs,
                        optionRadius: AppRadius.scoresheetTab,
                        onSelected: (side) => setState(() {
                          _side = side;
                          _selected = null;
                          _pickingSub = false;
                          _toast = null;
                          _lastFactId = null;
                        }),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (players.isEmpty)
                        Text(
                          PartidoPage.emptyField,
                          style: AppText.partidoHint(context),
                        )
                      else
                        _NumberGrid(
                          players: players,
                          selected: _selected,
                          shirt: (e) => shirtOf(e, data),
                          name: (e) => names[e.playerId] ?? e.playerId,
                          yellow: (e) => sheet.yellowsOf(e.playerId) > 0,
                          goals: (e) => sheet.goalsOf(e.playerId),
                          onTap: (e) => _select(
                            _selected == e.playerId ? null : e.playerId,
                          ),
                        ),
                      const SizedBox(height: AppSpacing.md),
                      _Panel(
                        child: selected != null && _pickingSub
                            ? _SubPicker(
                                outShirt: shirtOf(selected, data),
                                outName:
                                    names[selected.playerId] ??
                                    selected.playerId,
                                subs: [
                                  for (final e in sheet.lineupOf(
                                    _side,
                                    LineupRole.substitute,
                                  ))
                                    if (e.signed &&
                                        !onField.contains(e.playerId))
                                      e,
                                ],
                                shirt: (e) => shirtOf(e, data),
                                name: (e) => names[e.playerId] ?? e.playerId,
                                onPick: (e) => _add(
                                  FactKind.substitution,
                                  playerId: selected.playerId,
                                  playerInId: e.playerId,
                                ),
                                onCancel: () =>
                                    setState(() => _pickingSub = false),
                              )
                            : selected != null
                            ? _Actions(
                                title: PartidoPage.selected(
                                  shirtOf(selected, data),
                                  names[selected.playerId] ?? selected.playerId,
                                ),
                                onGoal: () => _add(
                                  FactKind.goal,
                                  playerId: selected.playerId,
                                ),
                                onYellow: () => _add(
                                  FactKind.yellow,
                                  playerId: selected.playerId,
                                ),
                                onRed: () => _add(
                                  FactKind.red,
                                  playerId: selected.playerId,
                                ),
                                onSub: () => setState(() => _pickingSub = true),
                                onOwnGoal: () => _add(
                                  FactKind.ownGoal,
                                  playerId: selected.playerId,
                                ),
                              )
                            : _toast != null
                            ? _Toast(text: _toast!, onUndo: _undo)
                            : _Hint(
                                unknownGoal: PartidoPage.unknownGoalLabel(
                                  clubName,
                                ),
                                onUnknownGoal: () => _add(FactKind.unknownGoal),
                              ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      OutlinedButton.icon(
                        key: const ValueKey('partido-registro'),
                        onPressed: () => openFactLog(context, widget.matchId),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(
                            AppSizes.actionButton,
                          ),
                          foregroundColor: c.text,
                          side: BorderSide(
                            color: review.isEmpty ? c.inverse : c.danger,
                            width: AppSizes.lineupBorder,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                        ),
                        icon: const Icon(Icons.list_alt_rounded),
                        label: Text(
                          RegistroPage.buttonLabel(
                            sheet.facts.length,
                            review.length,
                          ),
                          textAlign: TextAlign.center,
                          style: AppText.partidoUndo(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          StepFooter(
            label: PartidoPage.nextLabel,
            // TODO(etapa 6.6): abrir "Cierre". Mientras tanto vuelve a
            // Partidos de la fecha ("Paso 3 de 4: partido en juego").
            onNext: () => closeSheetSteps(context),
          ),
        ],
      ),
    );
  }
}

/// "A. Prat   1 – 0   U.L. Carrera" sobre la cabecera.
class _Score extends StatelessWidget {
  final String home;
  final String away;
  final int homeGoals;
  final int awayGoals;

  const _Score({
    required this.home,
    required this.away,
    required this.homeGoals,
    required this.awayGoals,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    label: '$home $homeGoals, $away $awayGoals',
    excludeSemantics: true,
    child: Row(
      key: const ValueKey('partido-marcador'),
      children: [
        Expanded(child: _TeamName(home, align: TextAlign.start)),
        const SizedBox(width: AppSpacing.sm),
        Text('$homeGoals – $awayGoals', style: AppText.partidoScore(context)),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: _TeamName(away, align: TextAlign.end)),
      ],
    ),
  );
}

/// Nombre del equipo en el marcador: corta entre palabras, nunca a mitad de
/// una. Si la palabra más larga no cabe, achica la letra lo justo.
class _TeamName extends StatelessWidget {
  final String name;
  final TextAlign align;

  const _TeamName(this.name, {required this.align});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final style = DefaultTextStyle.of(
        context,
      ).style.merge(AppText.partidoTeam(context));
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

/// Números de los jugadores en cancha, 4 por fila, con su amarilla y sus
/// goles al lado.
class _NumberGrid extends StatelessWidget {
  final List<LineupEntry> players;
  final String? selected;
  final int? Function(LineupEntry) shirt;
  final String Function(LineupEntry) name;
  final bool Function(LineupEntry) yellow;
  final int Function(LineupEntry) goals;
  final ValueChanged<LineupEntry> onTap;

  const _NumberGrid({
    required this.players,
    required this.selected,
    required this.shirt,
    required this.name,
    required this.yellow,
    required this.goals,
    required this.onTap,
  });

  static const int columns = 4;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rows = <Widget>[];
    for (var i = 0; i < players.length; i += columns) {
      if (i > 0) rows.add(const SizedBox(height: AppSpacing.sm));
      rows.add(
        Row(
          children: [
            for (var j = i; j < i + columns; j++) ...[
              if (j > i) const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: j < players.length
                    ? _number(context, c, players[j])
                    : const SizedBox.shrink(),
              ),
            ],
          ],
        ),
      );
    }
    return Column(
      key: const ValueKey('partido-numeros'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }

  Widget _number(BuildContext context, AppColors c, LineupEntry e) {
    final on = e.playerId == selected;
    final n = shirt(e);
    final g = goals(e);
    final y = yellow(e);
    final radius = BorderRadius.circular(AppRadius.md);
    return Semantics(
      button: true,
      selected: on,
      label: [
        'Número ${n ?? ''}, ${name(e)}',
        if (y) 'con amarilla',
        if (g > 0) '$g gol${g == 1 ? '' : 'es'}',
      ].join(', '),
      excludeSemantics: true,
      onTap: () => onTap(e),
      child: Material(
        color: on ? c.brandSoft : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: on ? c.inverse : c.border,
            width: AppSizes.numberButtonBorder,
          ),
        ),
        child: InkWell(
          key: ValueKey('numero-${e.playerId}'),
          borderRadius: radius,
          onTap: () => onTap(e),
          child: Container(
            constraints: const BoxConstraints(minHeight: AppSizes.numberButton),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${n ?? '–'}', style: AppText.partidoNumber(context)),
                  if (y) ...[
                    const SizedBox(width: AppSpacing.xs),
                    Container(
                      width: AppSizes.bookingMarkWidth,
                      height: AppSizes.bookingMarkHeight,
                      decoration: BoxDecoration(
                        color: c.cardYellow,
                        borderRadius: BorderRadius.circular(AppRadius.booking),
                        border: Border.all(
                          color: c.inverse,
                          width: AppSizes.cardBorder,
                        ),
                      ),
                    ),
                  ],
                  if (g > 0) ...[
                    const SizedBox(width: AppSpacing.xs),
                    Text('+$g', style: AppText.partidoGoals(context)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Recuadro blanco bajo los números (acciones, aviso o indicación).
class _Panel extends StatelessWidget {
  final Widget child;

  const _Panel({required this.child});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      key: const ValueKey('partido-panel'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: c.border, width: AppSizes.lineupBorder),
      ),
      child: child,
    );
  }
}

/// Botón grande de acción (Gol, Amarilla, Roja, Cambio…).
Widget _actionButton(
  BuildContext context, {
  required Key key,
  required String label,
  required VoidCallback onTap,
  required Color background,
  required Color foreground,
  required Color border,
}) => FilledButton(
  key: key,
  onPressed: onTap,
  style: FilledButton.styleFrom(
    minimumSize: const Size.fromHeight(AppSizes.actionButton),
    backgroundColor: background,
    foregroundColor: foreground,
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      side: BorderSide(color: border, width: AppSizes.lineupBorder),
    ),
  ),
  child: FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      label,
      style: AppText.partidoAction(context, color: foreground),
    ),
  ),
);

class _Actions extends StatelessWidget {
  final String title;
  final VoidCallback onGoal;
  final VoidCallback onYellow;
  final VoidCallback onRed;
  final VoidCallback onSub;
  final VoidCallback onOwnGoal;

  const _Actions({
    required this.title,
    required this.onGoal,
    required this.onYellow,
    required this.onRed,
    required this.onSub,
    required this.onOwnGoal,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget pair(Widget a, Widget b) => Row(
      children: [
        Expanded(child: a),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: b),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          key: const ValueKey('partido-elegido'),
          style: AppText.partidoSelected(context),
        ),
        const SizedBox(height: AppSpacing.gap),
        pair(
          _actionButton(
            context,
            key: const ValueKey('accion-gol'),
            label: PartidoPage.goalLabel,
            onTap: onGoal,
            background: c.surface,
            foreground: c.text,
            border: c.inverse,
          ),
          _actionButton(
            context,
            key: const ValueKey('accion-amarilla'),
            label: PartidoPage.yellowLabel,
            onTap: onYellow,
            background: c.cardYellow,
            foreground: c.onBrand,
            border: c.inverse,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        pair(
          _actionButton(
            context,
            key: const ValueKey('accion-roja'),
            label: PartidoPage.redLabel,
            onTap: onRed,
            background: c.cardRed,
            foreground: c.onClub,
            border: c.cardRed,
          ),
          _actionButton(
            context,
            key: const ValueKey('accion-cambio'),
            label: PartidoPage.subLabel,
            onTap: onSub,
            background: c.surface,
            foreground: c.text,
            border: c.inverse,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextButton(
          key: const ValueKey('accion-gol-en-contra'),
          onPressed: onOwnGoal,
          style: TextButton.styleFrom(
            minimumSize: const Size.fromHeight(AppSizes.undoButton),
            foregroundColor: c.text,
          ),
          child: Text(
            PartidoPage.ownGoalLabel,
            style: AppText.partidoUndo(context),
          ),
        ),
      ],
    );
  }
}

/// "¿Quién entra?": los suplentes que firmaron y aún no entran.
class _SubPicker extends StatelessWidget {
  final int? outShirt;
  final String outName;
  final List<LineupEntry> subs;
  final int? Function(LineupEntry) shirt;
  final String Function(LineupEntry) name;
  final ValueChanged<LineupEntry> onPick;
  final VoidCallback onCancel;

  const _SubPicker({
    required this.outShirt,
    required this.outName,
    required this.subs,
    required this.shirt,
    required this.name,
    required this.onPick,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Sale: ${PartidoPage.selected(outShirt, outName)}',
          style: AppText.partidoSelected(context),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(PartidoPage.whoInLabel, style: AppText.partidoHint(context)),
        const SizedBox(height: AppSpacing.sm),
        if (subs.isEmpty)
          Text(
            PartidoPage.noSubs,
            key: const ValueKey('partido-sin-suplentes'),
            style: AppText.titularesNotice(context),
          ),
        for (final e in subs) ...[
          _actionButton(
            context,
            key: ValueKey('entra-${e.playerId}'),
            label: PartidoPage.selected(shirt(e), name(e)),
            onTap: () => onPick(e),
            background: c.surface,
            foreground: c.text,
            border: c.inverse,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        TextButton(
          key: const ValueKey('cambio-cancelar'),
          onPressed: onCancel,
          style: TextButton.styleFrom(
            minimumSize: const Size.fromHeight(AppSizes.undoButton),
            foregroundColor: c.text,
          ),
          child: Text(
            PartidoPage.cancelLabel,
            style: AppText.partidoUndo(context),
          ),
        ),
      ],
    );
  }
}

/// Aviso verde tras anotar, con "Deshacer".
class _Toast extends StatelessWidget {
  final String text;
  final VoidCallback onUndo;

  const _Toast({required this.text, required this.onUndo});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSizes.numberButton),
      child: Row(
        children: [
          Icon(
            Icons.check_circle_outline_rounded,
            color: c.ok,
            size: AppSizes.toastIcon,
          ),
          const SizedBox(width: AppSpacing.gap),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                text,
                key: const ValueKey('partido-aviso'),
                style: AppText.partidoToast(context),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          OutlinedButton(
            key: const ValueKey('partido-deshacer'),
            onPressed: onUndo,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, AppSizes.undoButton),
              foregroundColor: c.text,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.card),
              side: BorderSide(color: c.inverse, width: AppSizes.lineupBorder),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
            ),
            child: Text(
              PartidoPage.undoLabel,
              style: AppText.partidoUndo(context),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Toca el número del jugador y elige qué pasó." y el gol sin jugador.
class _Hint extends StatelessWidget {
  final String unknownGoal;
  final VoidCallback onUnknownGoal;

  const _Hint({required this.unknownGoal, required this.onUnknownGoal});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSizes.numberButton),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(PartidoPage.hint, style: AppText.partidoHint(context)),
          ),
        ),
        TextButton(
          key: const ValueKey('accion-gol-sin-jugador'),
          onPressed: onUnknownGoal,
          style: TextButton.styleFrom(
            minimumSize: const Size.fromHeight(AppSizes.undoButton),
            foregroundColor: c.text,
          ),
          child: Text(
            unknownGoal,
            textAlign: TextAlign.center,
            style: AppText.partidoUndo(context),
          ),
        ),
      ],
    );
  }
}

/// "Registro del partido": todos los hechos en orden. Al tocar uno salen
/// "Cambiar jugador" y "Quitar". Los que quedaron sin sentido (p. ej. un
/// gol de quien entró en un cambio que se quitó) se marcan para revisar.
class RegistroPage extends StatelessWidget {
  final String matchId;

  const RegistroPage({super.key, required this.matchId});

  static const String title = 'Registro del partido';
  static const String empty = 'Aún no se anota nada.';
  static const String changeLabel = 'Cambiar jugador';
  static const String removeLabel = 'Quitar';
  static const String closeLabel = 'Cerrar';
  static const String reviewLabel = 'Revisar: no estaba en cancha';
  static const String subNotice =
      'Un cambio no se edita: quítalo y anótalo de nuevo.';
  static const String whoLabel = '¿De quién fue?';

  /// "Registro del partido (5)" y, si hay, "· 1 por revisar".
  static String buttonLabel(int facts, int review) =>
      ['$title ($facts)', if (review > 0) '$review por revisar'].join(' · ');

  /// Una línea del registro: "Gol · N° 9 Luis Contreras M.".
  static String describe(
    MatchFact f, {
    int? shirt,
    String? name,
    int? shirtIn,
    String? nameIn,
  }) {
    final who = f.playerId == null
        ? 'sin jugador'
        : [if (shirt != null) 'N° $shirt', ?name].join(' ');
    return switch (f.kind) {
      FactKind.goal => 'Gol · $who',
      FactKind.ownGoal => 'Gol en contra · $who',
      FactKind.unknownGoal => 'Gol · sin saber quién',
      FactKind.yellow => 'Amarilla · $who',
      FactKind.red => 'Roja · $who',
      FactKind.substitution =>
        'Cambio · sale $who, entra '
            '${[if (shirtIn != null) 'N° $shirtIn', ?nameIn].join(' ')}',
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final data = LeagueScope.of(context);
    final store = MatchSheetScope.maybeOf(context);
    final sheet = store?.sheetOf(matchId) ?? MatchSheet(matchId: matchId);
    final match = data.match(matchId);
    final names = {for (final p in data.players) p.id: p.name};
    String club(Side s) {
      final id = s == Side.home ? match?.homeId : match?.awayId;
      return data.club(id)?.name ?? id ?? '';
    }

    final review = sheet.factsToReview;
    String line(MatchFact f) => describe(
      f,
      shirt: f.playerId == null
          ? null
          : shirtOf(sheet.entryOf(f.playerId!), data),
      name: names[f.playerId],
      shirtIn: f.playerInId == null
          ? null
          : shirtOf(sheet.entryOf(f.playerInId!), data),
      nameIn: names[f.playerInId],
    );

    void show(String m) => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));

    Future<void> changePlayer(MatchFact f) async {
      final options = [
        for (final e in sheet.lineupOf(f.side))
          if (e.playerId != f.playerId) e,
      ];
      final picked = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: c.surface,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (context) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.8,
            ),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                0,
                AppSpacing.screen,
                AppSpacing.lg,
              ),
              children: [
                Text(whoLabel, style: AppText.partidoSelected(context)),
                const SizedBox(height: AppSpacing.sm),
                for (final e in options) ...[
                  _actionButton(
                    context,
                    key: ValueKey('cambiar-a-${e.playerId}'),
                    label: PartidoPage.selected(
                      shirtOf(e, data),
                      names[e.playerId] ?? e.playerId,
                    ),
                    onTap: () => Navigator.of(context).pop(e.playerId),
                    background: c.surface,
                    foreground: c.text,
                    border: c.inverse,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ],
            ),
          ),
        ),
      );
      if (picked == null) return;
      try {
        store?.save(
          store
              .sheetOf(matchId)!
              .changeFactPlayer(f.id, picked, at: DateTime.now()),
        );
      } on ScoresheetRejected catch (e) {
        show(e.message);
      }
    }

    Future<void> open(MatchFact f) async {
      final action = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: c.surface,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              0,
              AppSpacing.screen,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(line(f), style: AppText.partidoSelected(context)),
                Text(club(f.side), style: AppText.firmasPending(context)),
                const SizedBox(height: AppSpacing.md),
                if (f.kind == FactKind.substitution)
                  Text(subNotice, style: AppText.titularesNotice(context))
                else
                  _actionButton(
                    context,
                    key: const ValueKey('registro-cambiar'),
                    label: changeLabel,
                    onTap: () => Navigator.of(context).pop('cambiar'),
                    background: c.surface,
                    foreground: c.text,
                    border: c.inverse,
                  ),
                const SizedBox(height: AppSpacing.sm),
                _actionButton(
                  context,
                  key: const ValueKey('registro-quitar'),
                  label: removeLabel,
                  onTap: () => Navigator.of(context).pop('quitar'),
                  background: c.surface,
                  foreground: c.danger,
                  border: c.danger,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextButton(
                  key: const ValueKey('registro-cerrar'),
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(
                    minimumSize: const Size.fromHeight(AppSizes.undoButton),
                    foregroundColor: c.text,
                  ),
                  child: Text(closeLabel, style: AppText.partidoUndo(context)),
                ),
              ],
            ),
          ),
        ),
      );
      if (!context.mounted) return;
      if (action == 'quitar') {
        try {
          store?.save(
            store.sheetOf(matchId)!.removeFact(f.id, at: DateTime.now()),
          );
        } on ScoresheetRejected catch (e) {
          show(e.message);
        }
      } else if (action == 'cambiar') {
        await changePlayer(f);
      }
    }

    return Scaffold(
      backgroundColor: c.background,
      body: Column(
        children: [
          StepHeader(
            backLabel: PartidoPage.title,
            eyebrow: PartidoPage.eyebrow,
            title: title,
            step: 3,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: ListView(
              key: const ValueKey('registro-lista'),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.md,
                AppSpacing.screen,
                AppSpacing.xxl,
              ),
              children: [
                StepConstrained(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (sheet.facts.isEmpty)
                        Text(empty, style: AppText.partidoHint(context)),
                      for (final f in sheet.facts) ...[
                        _FactRow(
                          key: ValueKey('hecho-${f.id}'),
                          text: line(f),
                          club: club(f.side),
                          review: review.contains(f.id),
                          onTap: () => open(f),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FactRow extends StatelessWidget {
  final String text;
  final String club;
  final bool review;
  final VoidCallback onTap;

  const _FactRow({
    super.key,
    required this.text,
    required this.club,
    required this.review,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.md);
    return Semantics(
      button: true,
      label: [text, club, if (review) RegistroPage.reviewLabel].join('. '),
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: review ? c.danger : c.border,
            width: AppSizes.lineupBorder,
          ),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.gap,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(text, style: AppText.firmasName(context)),
                      Text(club, style: AppText.firmasPending(context)),
                      if (review)
                        Text(
                          RegistroPage.reviewLabel,
                          style: AppText.titularesSuspended(context),
                        ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: c.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
