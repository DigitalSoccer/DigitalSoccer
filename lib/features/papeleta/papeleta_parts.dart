import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/league_data.dart';
import '../../shared/check_mark.dart';
import '../../shared/club_shield.dart';
import '../../shared/fitted_name.dart';
import '../../shared/focus_outline.dart';
import '../../shared/header_back_button.dart';
import '../../shared/info_notice.dart';
import '../../shared/segmented.dart';
import '../../shared/striped_header.dart';
import '../../shared/suspended_badge.dart';
import 'papeleta_page.dart';

/// Partes de la papeleta digital (mockup "Papeleta").

/// Centra el contenido con un ancho máximo (pantallas anchas).
class Constrained extends StatelessWidget {
  final Widget child;

  const Constrained({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints:
              const BoxConstraints(maxWidth: PapeletaPage.maxContentWidth),
          child: child,
        ),
      );
}

// ---------------------------------------------------------------------------
// Cabecera negra (`padding: 12px 20px 22px 12px`).

class ScoresheetHeader extends StatelessWidget {
  final String title;
  final VoidCallback onBack;

  /// Sin clubes (partido que no existe) solo va la fila del título.
  final Club? home;
  final Club? away;
  final String? homeName;
  final String? awayName;

  /// `null`: sin marcador (aviso en lugar del formulario).
  final int? homeGoals;
  final int? awayGoals;
  final String? date;

  const ScoresheetHeader({
    super.key,
    required this.title,
    required this.onBack,
    this.home,
    this.away,
    this.homeName,
    this.awayName,
    this.homeGoals,
    this.awayGoals,
    this.date,
  });

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final homeName = this.homeName, awayName = this.awayName;
    final homeGoals = this.homeGoals, awayGoals = this.awayGoals;
    return StripedHeader(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md + top,
        AppSpacing.xl,
        AppSpacing.turnoHeaderBottom,
      ),
      child: Constrained(
        child: Column(
          children: [
            Row(
              children: [
                HeaderBackButton(
                  label: PapeletaPage.backLabel,
                  onTap: onBack,
                ),
                Expanded(
                  child: Semantics(
                    container: true,
                    header: true,
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      style: AppText.scoresheetTitle(context),
                    ),
                  ),
                ),
                const SizedBox(width: AppSizes.touchTarget),
              ],
            ),
            if (homeName != null && awayName != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  top: AppSpacing.tight,
                  start: AppSpacing.sm,
                ),
                child: Row(
                  key: const ValueKey('papeleta-cabecera-partido'),
                  children: [
                    _HeaderTeam(club: home, name: homeName),
                    Expanded(
                      child: Column(
                        children: [
                          if (homeGoals != null && awayGoals != null)
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '$homeGoals – $awayGoals',
                                key: const ValueKey('papeleta-cabecera-marcador'),
                                maxLines: 1,
                                style: AppText.scoresheetScore(context),
                              ),
                            ),
                          if (date case final date?) ...[
                            const SizedBox(height: AppSpacing.tight),
                            Text(
                              date,
                              textAlign: TextAlign.center,
                              style: AppText.scoresheetDate(context),
                            ),
                          ],
                        ],
                      ),
                    ),
                    _HeaderTeam(club: away, name: awayName),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Escudo de 48 con anillo blanco y el nombre, en una columna de 96.
class _HeaderTeam extends StatelessWidget {
  final Club? club;
  final String name;

  const _HeaderTeam({required this.club, required this.name});

  @override
  Widget build(BuildContext context) {
    final club = this.club;
    final scaler = MediaQuery.textScalerOf(context);
    return SizedBox(
      width: AppSizes.scoresheetTeamColumn,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (club != null) ...[
            ClubShield(
              club: club,
              size: AppSizes.scoresheetShield,
              ringColor: context.colors.onHeader,
              ringWidth: AppSizes.scoresheetShieldRing,
              initialsSize: AppText.scoresheetInitialsSize,
            ),
            const SizedBox(height: AppSpacing.tight),
          ],
          Text(
            name,
            textAlign: TextAlign.center,
            style: AppText.scoresheetHeaderTeam(
              context,
              size: fittedNameSize(
                name,
                AppText.scoresheetHeaderTeam(context),
                scaler,
                AppSizes.scoresheetTeamColumn,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tarjetas blancas (`border: 1px solid #E8E6DF; border-radius: 16px`).

BoxDecoration _cardDecoration(BuildContext context) {
  final c = context.colors;
  return BoxDecoration(
    color: c.surface,
    border: Border.all(color: c.border, width: AppSizes.cardBorder),
    borderRadius: BorderRadius.circular(AppRadius.lg),
  );
}

/// Marcador final de un equipo: − (borde negro), la cifra y + (amarillo).
/// En solo lectura, solo la cifra.
class ScoreStepper extends StatelessWidget {
  final String club;
  final int value;

  /// Con − y + (al llenar). En solo lectura no hay botones.
  final bool editable;

  /// `null`: deshabilitado (en 0 o mientras se envía).
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  const ScoreStepper({
    super.key,
    required this.club,
    required this.value,
    required this.editable,
    required this.onMinus,
    required this.onPlus,
  });

  @override
  Widget build(BuildContext context) {
    final number = Expanded(
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$value',
            maxLines: 1,
            semanticsLabel: '$club: $value',
            style: AppText.stepperValue(context),
          ),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(AppSpacing.gap),
      decoration: _cardDecoration(context),
      constraints: const BoxConstraints(
        minHeight: AppSizes.scoreStepper + 2 * AppSpacing.gap,
      ),
      child: Row(
        children: editable
            ? [
                _StepperButton(
                  sign: '−',
                  filled: false,
                  label: PapeletaPage.minusLabel(club),
                  onTap: onMinus,
                ),
                // Con letra grande en pantallas angostas, la cifra no toca
                // los botones.
                const SizedBox(width: AppSpacing.xs),
                number,
                const SizedBox(width: AppSpacing.xs),
                _StepperButton(
                  sign: '+',
                  filled: true,
                  label: PapeletaPage.plusLabel(club),
                  onTap: onPlus,
                ),
              ]
            : [number],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  final String sign;

  /// + amarillo sin borde; − blanco con borde negro.
  final bool filled;
  final String label;
  final VoidCallback? onTap;

  const _StepperButton({
    required this.sign,
    required this.filled,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      // La acción de toque va aquí: `excludeSemantics` descarta la del hijo.
      onTap: onTap,
      child: Material(
        color: filled ? c.brand : c.surface,
        shape: CircleBorder(
          side: filled
              ? BorderSide.none
              : BorderSide(color: c.text, width: AppSizes.scoreStepperBorder),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox.square(
            dimension: AppSizes.scoreStepper,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  sign,
                  style: AppText.stepperSign(
                    context,
                    color: filled ? c.onBrand : c.text,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ÁRBITRO y TURNO (`padding: 12px 14px`).
class InfoCard extends StatelessWidget {
  final String title;
  final String value;

  const InfoCard({super.key, required this.title, required this.value});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.card,
          vertical: AppSpacing.md,
        ),
        decoration: _cardDecoration(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AppText.scoresheetCardTitle(context)),
            const SizedBox(height: AppSpacing.xs),
            Text(value, style: AppText.scoresheetCardValue(context)),
          ],
        ),
      );
}

// ---------------------------------------------------------------------------
// Alineación y tarjetas.

/// Una fila de la alineación: el jugador y lo marcado.
class LineupEntry {
  final String playerId;

  /// `null` si el jugador no está en los datos (no debería pasar).
  final int? number;
  final String name;
  final bool present;
  final int goals;
  final bool yellow;
  final bool red;

  /// Cumple suspensión: la fila lleva la insignia "Suspendido" (se puede
  /// marcar presente igual; la asociación lo revisa al validar).
  final bool suspended;

  const LineupEntry({
    required this.playerId,
    required this.number,
    required this.name,
    required this.present,
    required this.goals,
    required this.yellow,
    required this.red,
    this.suspended = false,
  });

  factory LineupEntry.fromLine(ScoresheetLine line, Player? player,
          {bool suspended = false}) =>
      LineupEntry(
        playerId: line.playerId,
        number: player?.number,
        name: player?.name ?? line.playerId,
        present: line.present,
        goals: line.goals,
        yellow: line.yellow,
        red: line.red,
        suspended: suspended,
      );

  /// Lo que anuncia el lector de pantalla en solo lectura: "7, Juan Pérez
  /// A., suspendido, presente, 1 gol, tarjeta amarilla".
  /// TODO(decisión): el mockup no dice qué anuncia en solo lectura.
  String get readOnlyLabel => [
        if (number != null) '$number',
        name,
        if (suspended) SuspendedBadge.label.toLowerCase(),
        present ? 'presente' : 'ausente',
        if (goals > 0) goals == 1 ? '1 gol' : '$goals goles',
        if (yellow) PapeletaPage.yellowLabel.toLowerCase(),
        if (red) PapeletaPage.redLabel.toLowerCase(),
      ].join(', ');
}

enum LineupMode {
  /// Se puede marcar.
  edit,

  /// Mientras se envía: los botones se ven, deshabilitados.
  locked,

  /// Papeleta enviada: sin botones; cada fila se anuncia con una etiqueta.
  readOnly,
}

class Lineup extends StatelessWidget {
  final String homeName;
  final String awayName;
  final bool showingAway;
  final ValueChanged<bool> onShowAway;
  final List<LineupEntry> entries;
  final LineupMode mode;
  final ValueChanged<String> onTogglePresent;
  final ValueChanged<String> onGoal;
  final ValueChanged<String> onYellow;
  final ValueChanged<String> onRed;

  const Lineup({
    super.key,
    required this.homeName,
    required this.awayName,
    required this.showingAway,
    required this.onShowAway,
    required this.entries,
    required this.mode,
    required this.onTogglePresent,
    required this.onGoal,
    required this.onYellow,
    required this.onRed,
  });

  /// Ancho de los cuatro botones con su separación (`gap: 8px`).
  static const double _buttonsWidth =
      4 * (AppSpacing.sm + AppSizes.lineupButton);

  /// Ancho de la palabra más larga de [names] con [style].
  static double _widestWord(
      Iterable<String> names, TextStyle style, TextScaler scaler) {
    var max = 0.0;
    for (final name in names) {
      for (final word in name.split(' ')) {
        final painter = TextPainter(
          text: TextSpan(text: word, style: style),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
          maxLines: 1,
        )..layout();
        if (painter.width > max) max = painter.width;
        painter.dispose();
      }
    }
    return max;
  }

  @override
  Widget build(BuildContext context) {
    final present = entries.where((e) => e.present).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _LineupTitle(
          count: PapeletaPage.presentCount(present, entries.length),
        ),
        const SizedBox(height: AppSpacing.gap),
        SegmentedChoice<bool>(
          key: const ValueKey('papeleta-equipos'),
          options: [(false, homeName), (true, awayName)],
          selected: showingAway,
          onSelected: onShowAway,
          trackRadius: AppRadius.scoresheetTabs,
          optionRadius: AppRadius.scoresheetTab,
        ),
        const SizedBox(height: AppSpacing.gap),
        Container(
          key: const ValueKey('papeleta-jugadores'),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          decoration: _cardDecoration(context),
          child: LayoutBuilder(builder: _table),
        ),
      ],
    );
  }

  Widget _table(BuildContext context, BoxConstraints constraints) {
    final scaler = MediaQuery.textScalerOf(context);
    // Ancho del nombre junto a los botones. Si la palabra más larga de un
    // nombre no cabe ni achicada al 70 % (pantallas angostas o letra
    // grande), los botones bajan a una segunda línea en todas las filas.
    final beside = constraints.maxWidth -
        AppSizes.scoresheetNumberColumn -
        AppSpacing.sm -
        _buttonsWidth;
    final minStyle = AppText.lineupName(
      context,
      size: AppText.lineupNameSize * kMinNameScale,
    );
    final stacked = beside <= 0 ||
        _widestWord([for (final e in entries) e.name], minStyle, scaler) >
            beside;
    // Los cuatro rótulos se achican juntos si el más ancho no cabe en su
    // columna (letra grande).
    final headScale = uniformFitScale(
      PapeletaPage.lineupHeads,
      (s) => AppText.lineupHead(context, scale: s),
      scaler,
      AppSizes.lineupButton,
    );
    final nameWidth = stacked
        ? constraints.maxWidth -
            AppSizes.scoresheetNumberColumn -
            AppSpacing.sm
        : beside;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSizes.lineupHead),
            child: Row(
              children: [
                const Spacer(),
                for (final head in PapeletaPage.lineupHeads) ...[
                  const SizedBox(width: AppSpacing.sm),
                  SizedBox(
                    width: AppSizes.lineupButton,
                    child: Text(
                      head,
                      maxLines: 1,
                      softWrap: false,
                      textAlign: TextAlign.center,
                      style: AppText.lineupHead(context, scale: headScale),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (entries.isEmpty)
          _RowFrame(
            child: Text(
              PapeletaPage.emptyRoster,
              key: const ValueKey('papeleta-sin-jugadores'),
              style: AppText.lineupEmpty(context),
            ),
          )
        else
          for (final e in entries)
            _PlayerRow(
              key: ValueKey('papeleta-jugador-${e.playerId}'),
              entry: e,
              mode: mode,
              stacked: stacked,
              nameSize: fittedNameSize(
                e.name,
                AppText.lineupName(context),
                scaler,
                nameWidth,
              ),
              onTogglePresent: () => onTogglePresent(e.playerId),
              onGoal: () => onGoal(e.playerId),
              onYellow: () => onYellow(e.playerId),
              onRed: () => onRed(e.playerId),
            ),
      ],
    );
  }
}

/// Fila de la alineación: borde superior y alto mínimo de 48.
class _RowFrame extends StatelessWidget {
  final Widget child;

  const _RowFrame({required this.child});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: context.colors.divider,
              width: AppSizes.cardBorder,
            ),
          ),
        ),
        child: ConstrainedBox(
          constraints:
              const BoxConstraints(minHeight: AppSizes.lineupPlayerRow),
          child: Align(alignment: AlignmentDirectional.centerStart, child: child),
        ),
      );
}

class _PlayerRow extends StatelessWidget {
  final LineupEntry entry;
  final LineupMode mode;
  final bool stacked;
  final double nameSize;
  final VoidCallback onTogglePresent;
  final VoidCallback onGoal;
  final VoidCallback onYellow;
  final VoidCallback onRed;

  const _PlayerRow({
    super.key,
    required this.entry,
    required this.mode,
    required this.stacked,
    required this.nameSize,
    required this.onTogglePresent,
    required this.onGoal,
    required this.onYellow,
    required this.onRed,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = entry;
    final edit = mode == LineupMode.edit;
    final semantic = mode != LineupMode.readOnly;
    // Un ausente no puede tener goles ni tarjetas: sus botones se
    // desactivan.
    final canMark = edit && e.present;
    final blackCardSide = AppBorders.blackCard(context).top;

    final buttons = [
      _SquareButton(
        label: PapeletaPage.presentLabel,
        semantic: semantic,
        toggled: e.present,
        onTap: edit ? onTogglePresent : null,
        background: e.present ? c.blackCard : c.surface,
        side: e.present
            ? blackCardSide
            : BorderSide(color: c.text, width: AppSizes.lineupButtonBorder),
        child: e.present
            ? CheckMark(
                size: AppSizes.lineupCheck,
                strokeWidth: AppSizes.lineupCheckStroke,
                color: c.brand,
              )
            : null,
      ),
      _SquareButton(
        label: PapeletaPage.goalLabel,
        semantic: semantic,
        value: '${e.goals}',
        onTap: canMark ? onGoal : null,
        background: e.goals > 0 ? c.brand : c.surface,
        side: e.goals > 0
            ? BorderSide.none
            : BorderSide(
                color: c.borderStrong, width: AppSizes.lineupButtonBorder),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '${e.goals}',
            style: AppText.lineupGoals(
              context,
              color: e.goals > 0 ? c.onBrand : c.textMuted,
            ),
          ),
        ),
      ),
      _SquareButton(
        label: PapeletaPage.yellowLabel,
        semantic: semantic,
        toggled: e.yellow,
        onTap: canMark ? onYellow : null,
        background: c.surface,
        side: BorderSide(
          color: e.yellow ? c.text : c.borderStrong,
          width: AppSizes.lineupButtonBorder,
        ),
        child: _Booking(
          color: e.yellow ? c.cardYellow : c.divider,
          border: e.yellow ? c.onBrand : c.borderStrong,
        ),
      ),
      _SquareButton(
        label: PapeletaPage.redLabel,
        semantic: semantic,
        toggled: e.red,
        onTap: canMark ? onRed : null,
        background: c.surface,
        side: BorderSide(
          color: e.red ? c.text : c.borderStrong,
          width: AppSizes.lineupButtonBorder,
        ),
        child: _Booking(
          color: e.red ? c.cardRed : c.divider,
          border: e.red ? c.cardRed : c.borderStrong,
        ),
      ),
    ];
    final buttonRow = [
      for (final b in buttons) ...[
        const SizedBox(width: AppSpacing.sm),
        b,
      ],
    ];

    final number = SizedBox(
      width: AppSizes.scoresheetNumberColumn,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          e.number == null ? '' : '${e.number}',
          style: AppText.lineupNumber(context),
        ),
      ),
    );
    final nameText =
        Text(e.name, style: AppText.lineupName(context, size: nameSize));
    // Número y nombre. Suspendido: la insignia del detalle del equipo bajo
    // el nombre (el número sigue en la línea del nombre); con letra grande
    // en pantallas angostas se achica (no se desborda).
    final identity = e.suspended
        ? Column(
            key: ValueKey('papeleta-suspendido-${e.playerId}'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Centrados, como las demás filas (`align-items: center`).
              Row(
                children: [
                  number,
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: nameText),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: AppSizes.scoresheetNumberColumn + AppSpacing.sm,
                ),
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: SuspendedBadge(),
                ),
              ),
            ],
          )
        : Row(
            children: [
              number,
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: nameText),
            ],
          );

    Widget content = stacked
        ? Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                identity,
                const SizedBox(height: AppSpacing.xs),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: buttonRow,
                ),
              ],
            ),
          )
        : Row(
            children: [
              Expanded(
                // Con la insignia, el nombre no toca los bordes de la fila.
                child: e.suspended
                    ? Padding(
                        padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.xs),
                        child: identity,
                      )
                    : identity,
              ),
              ...buttonRow,
            ],
          );

    if (!semantic) {
      content = Semantics(
        container: true,
        label: e.readOnlyLabel,
        excludeSemantics: true,
        child: content,
      );
    } else {
      content = Semantics(container: true, child: content);
    }

    // Como el mockup, la atenuación del ausente incluye el separador de
    // arriba (el `border-top` está en la misma fila).
    return Opacity(
      opacity: e.present ? 1 : AppOpacity.absent,
      child: _RowFrame(child: content),
    );
  }
}

/// Botón cuadrado de 40 (`border-radius: 12px`) de la alineación. En solo
/// lectura ([semantic] falso) es solo un dibujo: el lector lee la fila.
class _SquareButton extends StatelessWidget {
  final String label;
  final bool semantic;
  final bool? toggled;
  final String? value;
  final VoidCallback? onTap;
  final Color background;
  final BorderSide side;
  final Widget? child;

  const _SquareButton({
    required this.label,
    required this.semantic,
    this.toggled,
    this.value,
    required this.onTap,
    required this.background,
    required this.side,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final box = Material(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lineupButton),
        side: side,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.lineupButton),
        onTap: onTap,
        child: SizedBox.square(
          dimension: AppSizes.lineupButton,
          child: Center(child: child),
        ),
      ),
    );
    if (!semantic) return ExcludeSemantics(child: box);
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      toggled: toggled,
      label: label,
      value: value,
      excludeSemantics: true,
      // La acción de toque va aquí: `excludeSemantics` descarta la del hijo.
      onTap: onTap,
      child: box,
    );
  }
}

/// Tarjeta dibujada (14×19, `border-radius: 2px`, borde de 1).
class _Booking extends StatelessWidget {
  final Color color;
  final Color border;

  const _Booking({required this.color, required this.border});

  @override
  Widget build(BuildContext context) => Container(
        width: AppSizes.bookingWidth,
        height: AppSizes.bookingHeight,
        decoration: BoxDecoration(
          color: color,
          border: Border.all(color: border, width: AppSizes.bookingBorder),
          borderRadius: BorderRadius.circular(AppRadius.booking),
        ),
      );
}

// ---------------------------------------------------------------------------
// Informe arbitral.

class ReportField extends StatelessWidget {
  /// `null` en solo lectura: se muestra [readOnlyText] en la misma caja.
  final TextEditingController? controller;
  final FocusNode focusNode;
  final bool enabled;
  final String readOnlyText;

  const ReportField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.readOnlyText,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final controller = this.controller;
    const padding = EdgeInsets.symmetric(
      horizontal: AppSpacing.card,
      vertical: AppSpacing.md,
    );
    final Widget field;
    if (controller == null) {
      field = Container(
        key: const ValueKey('papeleta-informe-texto'),
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: c.surface,
          border: Border.all(
              color: c.borderStrong, width: AppSizes.reportBorder),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Text(readOnlyText, style: AppText.reportField(context)),
      );
    } else {
      // Radio y borde vienen del tema. Con el foco, el borde no cambia y se
      // agrega el contorno por fuera, como en el mockup.
      final border = Theme.of(context).inputDecorationTheme.enabledBorder;
      field = FocusOutline(
        focusNode: focusNode,
        radius: AppRadius.md,
        child: TextField(
          key: const ValueKey('papeleta-informe-campo'),
          controller: controller,
          focusNode: focusNode,
          enabled: enabled,
          minLines: AppSizes.reportLines,
          maxLines: AppSizes.reportLines,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          style: AppText.reportField(context),
          decoration: InputDecoration(
            hintText: PapeletaPage.reportHint,
            hintStyle: AppText.reportField(context, color: c.textFaint),
            contentPadding: padding,
            focusedBorder: border,
            disabledBorder: border,
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          header: true,
          child: Text(
            PapeletaPage.reportTitle,
            style: AppText.scoresheetSection(context),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        field,
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Barra de abajo (`padding: 12px 16px 16px 16px; border-top`).

class BottomBar extends StatelessWidget {
  final Widget child;

  const BottomBar({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(
          top: BorderSide(color: c.border, width: AppSizes.cardBorder),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Constrained(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.md,
              AppSpacing.screen,
              AppSpacing.lg,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// "Enviar papeleta" (amarillo, 56 de alto). Mientras se envía queda
/// deshabilitado con un indicador.
class SendButton extends StatelessWidget {
  final bool sending;
  final VoidCallback onPressed;

  const SendButton({super.key, required this.sending, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      liveRegion: sending,
      child: FilledButton(
        key: const ValueKey('papeleta-enviar'),
        onPressed: sending ? null : onPressed,
        child: sending
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox.square(
                    dimension: AppSizes.buttonProgress,
                    child: CircularProgressIndicator(
                      strokeWidth: AppSizes.buttonProgressStroke,
                      // El color del texto del botón deshabilitado.
                      color: c.textMuted,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  const Flexible(
                    child: Text(
                      PapeletaPage.sending,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              )
            : const Text(PapeletaPage.sendLabel, textAlign: TextAlign.center),
      ),
    );
  }
}

/// Barra negra "Papeleta enviada" (`min-height: 56px; padding: 0 16px`).
class SentBar extends StatelessWidget {
  final String title;
  final String body;
  final VoidCallback onBack;

  /// Región viva (el lector la anuncia): solo cuando la papeleta pasa a
  /// enviada en la misma pantalla, no al abrir una ya enviada.
  final bool announce;

  const SentBar({
    super.key,
    required this.title,
    required this.body,
    required this.onBack,
    this.announce = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      liveRegion: announce,
      child: Container(
        key: const ValueKey('papeleta-enviada'),
        constraints: const BoxConstraints(minHeight: AppSizes.sentBar),
        // Sin relleno vertical en el mockup; con letra grande, el texto no
        // toca el borde.
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: c.blackCard,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          // Solo en oscuro, por fuera.
          border: AppBorders.blackCard(context),
        ),
        child: Row(
          children: [
            ExcludeSemantics(
              child: CheckMark(
                size: AppSizes.sentCheck,
                strokeWidth: AppSizes.sentCheckStroke,
                color: c.brand,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.sentTitle(context)),
                  Text(body, style: AppText.sentBody(context)),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Semantics(
              container: true,
              button: true,
              label: PapeletaPage.sentBack,
              excludeSemantics: true,
              onTap: onBack,
              // Material propio: la onda del toque se ve sobre el negro.
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  key: const ValueKey('papeleta-volver'),
                  onTap: onBack,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: AppSizes.touchTarget,
                      minWidth: AppSizes.touchTarget,
                    ),
                    child: Center(
                      child: Text(
                        PapeletaPage.sentBack,
                        style: AppText.sentAction(context),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Confirmación del envío (no está en el mockup).

class ConfirmSendDialog extends StatelessWidget {
  /// "Bdo. O'Higgins 2 – 1 Unión Angamos".
  final String summary;

  /// Goles por jugador que no suman el marcador (no bloquean).
  final List<String> warnings;

  const ConfirmSendDialog({
    super.key,
    required this.summary,
    required this.warnings,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AlertDialog(
      key: const ValueKey('papeleta-confirmacion'),
      backgroundColor: c.surface,
      title: Text(PapeletaPage.confirmTitle,
          style: AppText.dialogTitle(context)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              summary,
              key: const ValueKey('papeleta-confirmacion-marcador'),
              style: AppText.strong(context),
            ),
            if (warnings.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              InfoNotice(
                key: const ValueKey('papeleta-confirmacion-avisos'),
                text: warnings.join('\n'),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Text(PapeletaPage.confirmBody, style: AppText.dialogBody(context)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text(PapeletaPage.confirmCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text(PapeletaPage.confirmSend),
        ),
      ],
    );
  }
}

/// "Alineación y tarjetas" y "N de M presentes" alineados por la línea base
/// (`align-items: baseline`), el conteo a la derecha. Si no caben en una
/// línea (pantalla angosta o letra grande), el conteo baja bajo el título.
class _LineupTitle extends StatelessWidget {
  final String count;

  const _LineupTitle({required this.count});

  @override
  Widget build(BuildContext context) {
    final titleStyle = AppText.scoresheetSection(context);
    final countStyle = AppText.presentCount(context);
    final scaler = MediaQuery.textScalerOf(context);
    final title = Semantics(
      container: true,
      header: true,
      child: Text(PapeletaPage.lineupTitle, style: titleStyle),
    );
    final countText = Text(
      count,
      key: const ValueKey('papeleta-presentes'),
      style: countStyle,
    );
    double widthOf(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final needed = widthOf(PapeletaPage.lineupTitle, titleStyle) +
            AppSpacing.sm +
            widthOf(count, countStyle);
        // Medio píxel de holgura: el texto dibujado redondea hacia arriba.
        if (needed <= constraints.maxWidth - 0.5) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              title,
              const Spacer(),
              const SizedBox(width: AppSpacing.sm),
              countText,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            title,
            const SizedBox(height: AppSpacing.xs),
            countText,
          ],
        );
      },
    );
  }
}
