import 'package:flutter/material.dart';

import '../../core/business_rules.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../data/league_data.dart';
import '../../data/league_scope.dart';
import '../../shared/club_shield.dart';
import '../../shared/empty_notice.dart';
import '../../shared/fitted_name.dart';
import '../../shared/header_back_button.dart';
import '../../shared/striped_header.dart';
import '../inicio/inicio_page.dart';
import '../inicio/overlap_layout.dart';
import '../suscripcion/suscripcion_route.dart';

/// Lo que muestra el perfil según quién lo mira.
/// TODO(decisión): diferencia del perfil con y sin suscripción (cambio
/// pedido; el mockup solo dibuja el perfil completo del suscriptor).
enum PlayerProfileView {
  /// Perfil de otro jugador (desde el plantel): cabecera, aviso de
  /// suspensión y las cuatro cifras. Sin asistencia, beneficios ni
  /// invitación a suscribirse.
  public,

  /// Perfil propio sin suscripción: cabecera y cifras; asistencia y
  /// beneficios atenuados y sin datos, con "Hazte suscriptor por $1.000".
  locked,

  /// Perfil propio con suscripción: el mockup completo.
  full,
}

/// Perfil de jugador (mockup "Jugador"): cabecera negra con franjas y
/// "Volver"; tarjeta con el avatar genérico, la serie, el nombre y el club,
/// y el aviso "Suspendido la próxima fecha"; cuatro cifras (partidos, goles,
/// amarillas y rojas); asistencia de las últimas fechas y "Beneficios de tu
/// suscripción".
///
/// Se abre con `openPlayerProfile` dentro de la pestaña desde donde se pide.
/// Todo se CALCULA desde los resultados ya cargados
/// (`LeagueData.playerStats`): no hay esqueleto propio.
class JugadorPage extends StatelessWidget {
  final String playerId;

  const JugadorPage({super.key, required this.playerId});

  /// Ancho máximo del contenido en pantallas anchas (igual que Inicio).
  static const double maxContentWidth = InicioPage.maxContentWidth;

  /// Fechas que muestra la asistencia (las del mockup: F1 a F10). Son las
  /// últimas que jugó el equipo, y el conteo es sobre ellas.
  /// TODO(decisión): cuántas fechas muestra la asistencia.
  static const int attendanceRounds = 10;

  static const String suspendedNotice = 'Suspendido la próxima fecha';
  static const String attendanceTitle = 'Asistencia';
  static const String benefitsTitle = 'Beneficios de tu suscripción';

  /// TODO(decisión): el mockup no dibuja el perfil sin suscripción; para
  /// quien aún no la tiene, "tu suscripción" pasa a "la suscripción".
  static const String lockedBenefitsTitle = 'Beneficios de la suscripción';

  /// Lo que anuncia el lector de pantalla en lo bloqueado.
  /// TODO(decisión): texto mínimo, el mockup no lo dibuja.
  static const String lockedHint = 'Disponible con la suscripción';

  /// Invitación a suscribirse (mismo texto que Más).
  static String get subscribeLabel =>
      'Hazte suscriptor por ${formatClp(BusinessRules.playerSubscription)}';

  /// TODO(decisión): el mockup no dibuja a un jugador cuyo equipo aún no
  /// juega; texto mínimo.
  static const String noRounds = 'Aún no hay fechas jugadas.';

  /// TODO(decisión): el mockup no dibuja un jugador que no existe (p. ej.
  /// una cuenta con un jugador dado de baja); texto mínimo.
  static const String notFound = 'No encontramos a este jugador.';

  /// Perfil propio si es el jugador de la cuenta; si no, el público. El
  /// propio es completo con la suscripción activa (ver
  /// [Session.hasSubscription]) y bloqueado sin ella.
  static PlayerProfileView viewFor(Session? session, Player player) {
    final account = session?.account;
    if (session == null || account == null || account.playerId != player.id) {
      return PlayerProfileView.public;
    }
    return session.hasSubscription
        ? PlayerProfileView.full
        : PlayerProfileView.locked;
  }

  /// Las últimas [attendanceRounds] fechas de la asistencia, en orden.
  static List<(int, bool)> recentAttendance(PlayerStats stats) {
    final all = stats.attendance;
    return all.length <= attendanceRounds
        ? all
        : all.sublist(all.length - attendanceRounds);
  }

  /// "8 de 10 fechas" ("1 de 1 fecha" en singular).
  static String attendanceText(List<(int, bool)> rounds) {
    final present = rounds.where((r) => r.$2).length;
    final n = rounds.length;
    return '$present de $n ${n == 1 ? 'fecha' : 'fechas'}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final data = LeagueScope.of(context);
    final session = SessionScope.of(context).session;
    final player = data.player(playerId);
    void back() => Navigator.of(context).maybePop();

    if (player == null) {
      return Scaffold(
        backgroundColor: c.background,
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            _Header(onBack: back, bottom: AppSpacing.xxl),
            const _Constrained(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  0,
                  AppSpacing.screen,
                  AppSpacing.xxl,
                ),
                child: EmptyNotice(
                  key: ValueKey('jugador-no-encontrado'),
                  icon: Icons.person_off_outlined,
                  title: notFound,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final stats = data.playerStats(player.id);
    final view = viewFor(session, player);
    final benefits = data.profileBenefits;

    Widget section(Widget child, {double top = AppSpacing.xl}) => _Constrained(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
                AppSpacing.screen, top, AppSpacing.screen, 0),
            child: child,
          ),
        );

    return Scaffold(
      backgroundColor: c.background,
      body: ListView(
        key: PageStorageKey('jugador-${player.id}'),
        padding: EdgeInsets.zero,
        children: [
          OverlapLayout(
            overlap: AppSpacing.profileOverlap,
            header: _Header(onBack: back),
            card: _Constrained(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                child: _PlayerCard(
                  player: player,
                  club: data.club(player.clubId),
                  serie: data.serie(player.serieId),
                  suspended: stats.suspended,
                ),
              ),
            ),
          ),
          section(_StatsGrid(stats: stats), top: AppSpacing.card),
          if (view == PlayerProfileView.full) ...[
            section(_Attendance(rounds: recentAttendance(stats))),
            if (benefits.isNotEmpty)
              section(_Benefits(
                title: benefitsTitle,
                benefits: benefits,
                onTap: () => openSubscription(context),
              )),
          ],
          if (view == PlayerProfileView.locked) ...[
            section(const _LockedAttendance()),
            if (benefits.isNotEmpty)
              section(_Locked(
                label: '$lockedBenefitsTitle. $lockedHint',
                child: _Benefits(
                  title: lockedBenefitsTitle,
                  benefits: benefits,
                ),
              )),
            section(
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('jugador-suscribirse'),
                  onPressed: () => openSubscription(context),
                  child: Text(subscribeLabel, textAlign: TextAlign.center),
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xxl),
        ],
      ),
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
          constraints:
              const BoxConstraints(maxWidth: JugadorPage.maxContentWidth),
          child: child,
        ),
      );
}

// ---------------------------------------------------------------------------
// Cabecera negra con "Volver" (`padding: 12px 20px 70px 12px`).

class _Header extends StatelessWidget {
  final VoidCallback onBack;
  final double bottom;

  const _Header({
    required this.onBack,
    this.bottom = AppSpacing.profileHeaderBottom,
  });

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return StripedHeader(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md + top,
        AppSpacing.xl,
        bottom,
      ),
      child: _Constrained(
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: HeaderBackButton(label: 'Volver', onTap: onBack),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tarjeta del jugador: avatar, serie, nombre, club y suspensión.

class _PlayerCard extends StatelessWidget {
  final Player player;
  final Club? club;
  final Serie? serie;
  final bool suspended;

  const _PlayerCard({
    required this.player,
    required this.club,
    required this.serie,
    required this.suspended,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      key: const ValueKey('jugador-tarjeta'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.profileCardTop,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppRadius.profileCard),
        // Solo se ve en oscuro, para separar la tarjeta del fondo.
        border: AppBorders.raised(context),
        boxShadow: AppShadows.raised(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const _Avatar(),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    // Un nombre con una palabra que no cabe se achica (como
                    // el de un club), sin cortarse a la mitad.
                    final style = DefaultTextStyle.of(context)
                        .style
                        .merge(AppText.playerName(context));
                    final size = fittedNameSize(
                      player.name,
                      style,
                      MediaQuery.textScalerOf(context),
                      constraints.maxWidth,
                    );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (serie case final serie?) ...[
                          _SeriePill(serie: serie),
                          const SizedBox(height: AppSpacing.tight),
                        ],
                        Semantics(
                          header: true,
                          child: Text(
                            player.name,
                            key: const ValueKey('jugador-nombre'),
                            style: AppText.playerName(context, size: size),
                          ),
                        ),
                        if (club case final club?) ...[
                          const SizedBox(height: AppSpacing.xs),
                          _ClubLine(club: club),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
          if (suspended) ...[
            const SizedBox(height: AppSpacing.card),
            const _SuspensionNotice(),
          ],
        ],
      ),
    );
  }
}

/// Avatar genérico (el mockup no tiene foto): círculo gris con anillo
/// amarillo y el ícono de una persona.
class _Avatar extends StatelessWidget {
  const _Avatar();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ExcludeSemantics(
      child: Container(
        width: AppSizes.avatar,
        height: AppSizes.avatar,
        decoration: BoxDecoration(
          color: c.avatar,
          shape: BoxShape.circle,
          border: Border.all(color: c.brand, width: AppSizes.avatarRing),
        ),
        child: Icon(
          Icons.person_outline_rounded,
          size: AppSizes.avatarIcon,
          color: c.textMuted,
        ),
      ),
    );
  }
}

/// Píldora amarilla con la serie en mayúsculas ("S. SENIOR").
class _SeriePill extends StatelessWidget {
  final Serie serie;

  const _SeriePill({required this.serie});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: 'Serie ${serie.name}',
      excludeSemantics: true,
      child: Container(
        key: const ValueKey('jugador-serie'),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.seriePillX,
          vertical: AppSpacing.seriePillY,
        ),
        decoration: BoxDecoration(
          color: c.brand,
          borderRadius: BorderRadius.circular(AppRadius.seriePill),
        ),
        child: Text(
          serie.name.toUpperCase(),
          style: AppText.seriePill(context),
        ),
      ),
    );
  }
}

/// Escudo chico y nombre del club.
class _ClubLine extends StatelessWidget {
  final Club club;

  const _ClubLine({required this.club});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Club ${club.name}',
      excludeSemantics: true,
      child: Row(
        key: const ValueKey('jugador-club'),
        mainAxisSize: MainAxisSize.min,
        children: [
          ClubShield(
            club: club,
            size: AppSizes.profileClubShield,
            initialsSize: AppText.profileClubInitialsSize,
            initialsWeight: AppText.profileClubInitialsWeight,
          ),
          const SizedBox(width: AppSpacing.tight),
          Flexible(child: Text(club.name, style: AppText.muted(context))),
        ],
      ),
    );
  }
}

/// Aviso negro "Suspendido la próxima fecha".
class _SuspensionNotice extends StatelessWidget {
  const _SuspensionNotice();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      key: const ValueKey('jugador-suspendido'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.card,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: c.blackCard,
        // Por fuera: el relleno sigue siendo 12/14 como el mockup.
        border: AppBorders.blackCard(context),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Icon(
            Icons.block_rounded,
            size: AppSizes.suspensionIcon,
            color: c.brand,
          ),
          const SizedBox(width: AppSpacing.gap),
          Expanded(
            child: Text(
              JugadorPage.suspendedNotice,
              style: AppText.suspensionNotice(context),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Cuatro cifras: partidos, goles, amarillas y rojas.

class _StatsGrid extends StatelessWidget {
  final PlayerStats stats;

  const _StatsGrid({required this.stats});

  /// Cuatro tarjetas del mismo ancho (`repeat(4, 1fr); gap: 8px`).
  static const int _columns = 4;

  @override
  Widget build(BuildContext context) {
    final cards = [
      ('partidos', 'PARTIDOS', 'Partidos', stats.matches),
      ('goles', 'GOLES', 'Goles', stats.goals),
      ('amarillas', 'AMARILLAS', 'Amarillas', stats.yellows),
      ('rojas', 'ROJAS', 'Rojas', stats.reds),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        // Con letra grande o pantallas angostas las cuatro cifras se achican
        // lo mismo (lo que pida la más ancha), y los cuatro rótulos también
        // ("AMARILLAS"), en vez de achicarse cada uno por su cuenta.
        final card = (constraints.maxWidth -
                (_columns - 1) * AppSpacing.sm) /
            _columns;
        final inner =
            card - 2 * AppSpacing.xs - 2 * AppSizes.cardBorder;
        final scaler = MediaQuery.textScalerOf(context);
        final valueScale = uniformFitScale(
          [for (final c in cards) '${c.$4}'],
          (s) => AppText.profileStatValue(context, scale: s),
          scaler,
          inner,
        );
        final labelScale = uniformFitScale(
          [for (final c in cards) c.$2],
          (s) => AppText.profileStatLabel(context, scale: s),
          scaler,
          inner,
        );
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _StatCard(
                    key: ValueKey('jugador-${cards[i].$1}'),
                    label: cards[i].$2,
                    spoken: cards[i].$3,
                    value: cards[i].$4,
                    valueScale: valueScale,
                    labelScale: labelScale,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String spoken;
  final int value;

  /// Escala común de las cuatro cifras y de los cuatro rótulos.
  final double valueScale;
  final double labelScale;

  const _StatCard({
    super.key,
    required this.label,
    required this.spoken,
    required this.value,
    required this.valueScale,
    required this.labelScale,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      label: '$spoken: $value',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: c.surface,
          border: Border.all(color: c.border, width: AppSizes.cardBorder),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '$value',
              maxLines: 1,
              softWrap: false,
              style: AppText.profileStatValue(context, scale: valueScale),
            ),
            const SizedBox(height: AppSpacing.statLabelTop),
            Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: AppText.profileStatLabel(context, scale: labelScale),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Asistencia.

/// Tarjeta blanca de una sección del perfil (`border-radius: 18px`).
class _Card extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _Card({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      clipBehavior: Clip.antiAlias,
      padding: padding,
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border, width: AppSizes.cardBorder),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: child,
    );
  }
}

/// Título "Asistencia" y, a la derecha, el conteo (o el candado).
class _AttendanceTitle extends StatelessWidget {
  final Widget trailing;

  const _AttendanceTitle({required this.trailing});

  @override
  // `justify-content: space-between`: el título a la izquierda y el conteo
  // pegado a la derecha; con letra grande cada uno se parte en su mitad.
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Flexible(
            child: Semantics(
              header: true,
              child: Text(
                JugadorPage.attendanceTitle,
                style: AppText.profileSection(context),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Flexible(child: trailing),
        ],
      );
}

class _Attendance extends StatelessWidget {
  final List<(int, bool)> rounds;

  const _Attendance({required this.rounds});

  @override
  Widget build(BuildContext context) {
    return _Card(
      key: const ValueKey('jugador-asistencia'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _AttendanceTitle(
            trailing: Text(
              rounds.isEmpty ? '' : JugadorPage.attendanceText(rounds),
              key: const ValueKey('jugador-asistencia-total'),
              textAlign: TextAlign.end,
              style: AppText.attendanceCount(context),
            ),
          ),
          const SizedBox(height: AppSpacing.card),
          if (rounds.isEmpty)
            Text(JugadorPage.noRounds, style: AppText.body(context))
          else ...[
            _RoundSlots(
              children: [
                for (final (round, present) in rounds)
                  Semantics(
                    label: 'Fecha $round: ${present ? 'asistió' : 'no asistió'}',
                    excludeSemantics: true,
                    child: Column(
                      key: ValueKey('jugador-fecha-$round'),
                      children: [
                        _RoundBox(present: present),
                        const SizedBox(height: AppSpacing.xs),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'F$round',
                            maxLines: 1,
                            style: AppText.attendanceRound(context),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            ExcludeSemantics(
              child: Wrap(
                spacing: AppSpacing.lg,
                runSpacing: AppSpacing.xs,
                children: [
                  _LegendItem(present: true, label: 'Asistió'),
                  _LegendItem(present: false, label: 'No asistió'),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Los [JugadorPage.attendanceRounds] lugares de la fila de fechas, del
/// mismo ancho (`flex: 1; gap: 4px`); con menos fechas, los que sobran
/// quedan vacíos y los cuadros no se mueven.
class _RoundSlots extends StatelessWidget {
  final List<Widget> children;

  const _RoundSlots({required this.children});

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < JugadorPage.attendanceRounds; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: i < children.length ? children[i] : const SizedBox(),
            ),
          ],
        ],
      );
}

/// Cuadro de una fecha: negro si asistió, con borde si no; gris sin datos
/// (bloqueado).
class _RoundBox extends StatelessWidget {
  final bool? present;

  const _RoundBox({required this.present});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.attendanceBox);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.attendanceBox),
        child: Container(
          height: AppSizes.attendanceBox,
          decoration: switch (present) {
            true => BoxDecoration(color: c.inverse, borderRadius: radius),
            false => BoxDecoration(
                color: c.surface,
                border: Border.all(
                  color: c.inverse,
                  width: AppSizes.attendanceBorder,
                ),
                borderRadius: radius,
              ),
            null => BoxDecoration(color: c.lockedBox, borderRadius: radius),
          },
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final bool present;
  final String label;

  const _LegendItem({required this.present, required this.label});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.legendSwatch);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: AppSizes.legendSwatch,
          height: AppSizes.legendSwatch,
          decoration: present
              ? BoxDecoration(color: c.inverse, borderRadius: radius)
              : BoxDecoration(
                  border: Border.all(
                    color: c.inverse,
                    width: AppSizes.attendanceBorder,
                  ),
                  borderRadius: radius,
                ),
        ),
        const SizedBox(width: AppSpacing.tight),
        Text(label, style: AppText.legend(context)),
      ],
    );
  }
}

/// Asistencia sin suscripción: la misma tarjeta atenuada, con cuadros
/// grises sin fechas ni conteo (no muestra datos reales) y un candado.
/// TODO(decisión): cómo se ve lo bloqueado sin suscripción.
class _LockedAttendance extends StatelessWidget {
  const _LockedAttendance();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return _Locked(
      label: '${JugadorPage.attendanceTitle}. ${JugadorPage.lockedHint}',
      child: _Card(
        key: const ValueKey('jugador-asistencia-bloqueada'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _AttendanceTitle(
              trailing: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Icon(
                  Icons.lock_outline_rounded,
                  size: AppSizes.lockIcon,
                  color: c.text,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.card),
            _RoundSlots(
              children: [
                for (var i = 0; i < JugadorPage.attendanceRounds; i++)
                  const _RoundBox(present: null),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Bloque atenuado y sin interacción, que el lector anuncia con [label].
class _Locked extends StatelessWidget {
  final String label;
  final Widget child;

  const _Locked({required this.label, required this.child});

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        label: label,
        excludeSemantics: true,
        child: IgnorePointer(
          child: Opacity(opacity: AppOpacity.locked, child: child),
        ),
      );
}

// ---------------------------------------------------------------------------
// Beneficios de la suscripción.

class _Benefits extends StatelessWidget {
  final String title;
  final List<Benefit> benefits;

  /// Cada fila lleva a Suscripción (como el mockup); `null` = sin toque.
  final VoidCallback? onTap;

  const _Benefits({required this.title, required this.benefits, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('jugador-beneficios'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: AppText.profileSection(context)),
        ),
        const SizedBox(height: AppSpacing.gap),
        _Card(
          padding: EdgeInsets.zero,
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < benefits.length; i++)
                  _BenefitRow(
                    key: ValueKey('beneficio-${benefits[i].id}'),
                    benefit: benefits[i],
                    divider: i < benefits.length - 1,
                    onTap: onTap,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _BenefitRow extends StatelessWidget {
  final Benefit benefit;
  final bool divider;
  final VoidCallback? onTap;

  const _BenefitRow({
    super.key,
    required this.benefit,
    required this.divider,
    required this.onTap,
  });

  /// Ícono de Material para el nombre del archivo de datos.
  static IconData iconFor(String name) => switch (name) {
        'persona' => Icons.person_outline_rounded,
        'corazon' => Icons.favorite_border_rounded,
        'trofeo' => Icons.emoji_events_outlined,
        'calendario' => Icons.calendar_month_outlined,
        _ => Icons.star_outline_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final title = benefit.title ?? benefit.summary;
    final detail = benefit.detail;

    final row = Container(
      constraints: const BoxConstraints(minHeight: AppSizes.benefitRow),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        border:
            divider ? Border(bottom: BorderSide(color: c.divider)) : null,
      ),
      child: Row(
        children: [
          Container(
            width: AppSizes.benefitCircle,
            height: AppSizes.benefitCircle,
            decoration:
                BoxDecoration(color: c.brandSoft, shape: BoxShape.circle),
            child: Icon(
              iconFor(benefit.icon),
              size: AppSizes.benefitIcon,
              color: c.text,
            ),
          ),
          const SizedBox(width: AppSpacing.card),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.strong(context)),
                if (detail != null) ...[
                  const SizedBox(height: AppSpacing.hairline),
                  Text(detail, style: AppText.body(context)),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    return Semantics(
      button: onTap != null,
      label: [title, ?detail].join('. '),
      excludeSemantics: true,
      // La acción de toque va aquí: `excludeSemantics` descarta la del hijo.
      onTap: onTap,
      child: onTap == null ? row : InkWell(onTap: onTap, child: row),
    );
  }
}
