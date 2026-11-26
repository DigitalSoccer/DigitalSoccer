import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/league_data.dart';
import '../../data/league_scope.dart';
import '../../shared/club_shield.dart';
import '../../shared/date_format.dart';
import '../../shared/striped_header.dart';
import '../inicio/inicio_page.dart';

/// Detalle del partido (mockup "Partido", aprobado sin cambios: marcador,
/// clubes, fecha, resumen, alineaciones y árbitro).
///
/// Se abre desde Partidos (`openMatchDetail`) dentro de la pestaña, así que
/// la barra inferior sigue a la vista con "Partidos" activa, como en el
/// mockup.
///
/// Todo sale de los datos ya cargados (`LeagueScope`): el resumen, las
/// tarjetas y las alineaciones son los de la papeleta del partido.
class PartidoPage extends StatefulWidget {
  final Match match;

  const PartidoPage({super.key, required this.match});

  /// Ancho máximo del contenido en pantallas anchas (igual que Inicio).
  static const double maxContentWidth = InicioPage.maxContentWidth;

  /// Etiqueta bajo el marcador. El mockup solo dibuja "FINALIZADO".
  /// TODO(decisión): textos de los demás estados (mínimos, con el mismo
  /// diseño).
  static String statusLabel(MatchStatus status) => switch (status) {
    MatchStatus.finished => 'FINALIZADO',
    MatchStatus.pendingValidation => 'POR VALIDAR',
    MatchStatus.pendingReport => 'PENDIENTE',
    MatchStatus.suspended => 'SUSPENDIDO',
    MatchStatus.scheduled => 'PROGRAMADO',
  };

  /// El partido tiene papeleta (resultado, resumen y alineaciones): validada
  /// o enviada por el turno y por validar.
  /// TODO(asociación): ¿un resultado por validar se muestra al público?
  /// Opción por defecto: se muestra, con la etiqueta "POR VALIDAR".
  static bool hasReport(Match match) =>
      match.status == MatchStatus.finished ||
      match.status == MatchStatus.pendingValidation;

  /// Texto en lugar del marcador cuando no hay resultado: la hora si aún no
  /// se juega; si no, una raya.
  /// TODO(decisión): el mockup no dibuja el marcador sin resultado.
  static String scoreText(Match match) {
    if (hasReport(match) && match.hasScore) {
      return '${match.homeGoals} – ${match.awayGoals}';
    }
    return match.status == MatchStatus.scheduled ? match.time : '–';
  }

  /// Aviso del resumen cuando no hay papeleta.
  /// TODO(decisión): el mockup no dibuja estos casos; texto mínimo.
  static String noReportText(MatchStatus status) => switch (status) {
    MatchStatus.scheduled => 'El partido aún no se juega.',
    MatchStatus.suspended => 'Partido suspendido.',
    _ => 'El resultado aún no se carga.',
  };

  /// Partido jugado sin goles ni tarjetas.
  /// TODO(decisión): el mockup no dibuja un resumen vacío.
  static const String noEventsText = 'Sin goles ni tarjetas.';

  /// TODO(decisión): el mockup no dibuja un partido sin alineaciones.
  static const String noLineupText = 'Sin alineación registrada.';

  /// "Sáb 17 oct · 16:00 · Cancha Mario Osbén" (sin la fecha si no se
  /// conoce, sin la cancha si no tiene).
  static String infoLine(Match match, Round? round) => [
    if (round != null)
      shortDate(match.saturday ? round.saturday : round.sunday),
    match.time,
    if (match.field.isNotEmpty) match.field,
  ].join(' · ');

  @override
  State<PartidoPage> createState() => _PartidoPageState();
}

enum _View { summary, lineups }

class _PartidoPageState extends State<PartidoPage> {
  _View _view = _View.summary;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final data = LeagueScope.of(context);
    final match = widget.match;
    final home = data.club(match.homeId);
    final away = data.club(match.awayId);

    if (home == null || away == null) {
      // TODO(decisión): el mockup no dibuja un partido que no se encuentra.
      return Scaffold(
        backgroundColor: c.background,
        appBar: AppBar(),
        body: const _Message(text: 'No encontramos este partido.'),
      );
    }

    final round = data.round(match.round);
    final serie = data.serie(match.serieId);
    final report = PartidoPage.hasReport(match);

    final Widget content = switch (_view) {
      _View.summary => _Summary(
        match: match,
        report: report,
        turno: data.club(round?.turnoClubId),
      ),
      _View.lineups => _Lineups(match: match, home: home, away: away),
    };

    return Scaffold(
      backgroundColor: c.background,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _Header(
            title: serie == null
                ? 'Fecha ${match.round}'
                : 'Fecha ${match.round} · ${serie.name}',
            home: home,
            away: away,
            score: PartidoPage.scoreText(match),
            status: PartidoPage.statusLabel(match.status),
            info: PartidoPage.infoLine(match, round),
          ),
          _Constrained(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.card,
                AppSpacing.screen,
                0,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _TabButton(
                      label: 'Resumen',
                      selected: _view == _View.summary,
                      onTap: () => setState(() => _view = _View.summary),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _TabButton(
                      label: 'Alineaciones',
                      selected: _view == _View.lineups,
                      onTap: () => setState(() => _view = _View.lineups),
                    ),
                  ),
                ],
              ),
            ),
          ),
          _Constrained(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.card,
                AppSpacing.screen,
                0,
              ),
              child: content,
            ),
          ),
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
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: PartidoPage.maxContentWidth,
        ),
        child: child,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Cabecera: volver, fecha y serie, clubes con el marcador, día, hora y cancha.

class _Header extends StatelessWidget {
  /// Ancho de cada club en el mockup y el mínimo en pantallas angostas.
  static const double _teamWidth = 100;
  static const double _minTeamWidth = 88;

  /// Parte del ancho de la fila que ocupa cada club (a 390 px, 100).
  static const double _teamShare = 0.29;

  final String title;
  final Club home;
  final Club away;
  final String score;
  final String status;
  final String info;

  const _Header({
    required this.title,
    required this.home,
    required this.away,
    required this.score,
    required this.status,
    required this.info,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;

    return StripedHeader(
      // `padding: 12px 20px 26px 12px` del mockup, más la barra de estado.
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md + top,
        AppSpacing.xl,
        AppSpacing.headerBottom,
      ),
      child: _Constrained(
        child: Column(
          children: [
            Row(
              children: [
                _BackButton(onTap: () => Navigator.of(context).maybePop()),
                Expanded(
                  child: Semantics(
                    container: true,
                    header: true,
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.strong(
                        context,
                        size: 13,
                        color: c.onHeader,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSizes.touchTarget),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Padding(
              padding: const EdgeInsets.only(left: AppSpacing.sm),
              // Clubes de 100 de ancho como el mockup; en pantallas angostas
              // ceden espacio al marcador, que además se achica si no cabe.
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final teamWidth = (constraints.maxWidth * _teamShare).clamp(
                    _minTeamWidth,
                    _teamWidth,
                  );
                  return Row(
                    children: [
                      _Team(club: home, width: teamWidth),
                      Expanded(
                        child: Semantics(
                          container: true,
                          label: '${home.name} $score ${away.name}. $status',
                          excludeSemantics: true,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              children: [
                                Text(
                                  score,
                                  maxLines: 1,
                                  style: AppText.score(
                                    context,
                                    color: c.onHeader,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.gap,
                                    vertical: AppSpacing.xs,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.brand,
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.sm,
                                    ),
                                  ),
                                  child: Text(
                                    status,
                                    maxLines: 1,
                                    style: AppText.heavy(
                                      context,
                                      size: 11,
                                      color: c.onBrand,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      _Team(club: away, width: teamWidth),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              info,
              textAlign: TextAlign.center,
              style: AppText.muted(context, color: c.onHeaderMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  final VoidCallback onTap;

  const _BackButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      button: true,
      label: 'Volver a partidos',
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: AppSizes.touchTarget,
            height: AppSizes.touchTarget,
            child: Icon(
              Icons.chevron_left_rounded,
              size: AppSizes.backIcon,
              color: c.onHeader,
            ),
          ),
        ),
      ),
    );
  }
}

/// Escudo con anillo blanco y nombre del club.
class _Team extends StatelessWidget {
  final Club club;
  final double width;

  const _Team({required this.club, required this.width});

  /// Tamaño del nombre en el mockup (13/700).
  static const double nameSize = 13;

  /// Lo más que se achica el nombre: 70 % de su tamaño. Se mide con la
  /// escala de letra del teléfono, así que con letra grande el mínimo también
  /// crece (a 1,5 o más, nunca queda menor que el 13 del diseño).
  static const double minNameScale = 0.7;

  /// Tamaño del nombre (antes de la escala del teléfono) para que ninguna
  /// palabra se corte a la mitad: 13 si cabe; si la palabra más larga
  /// ("Ferrobadminton") no cabe en [width], lo justo para que quepa, sin
  /// bajar de [minNameScale]. Si ni así cabe, la palabra se parte.
  static double fittedNameSize(
    String name,
    TextStyle style,
    TextScaler scaler,
    double width,
  ) {
    double widest(double size) {
      var max = 0.0;
      for (final word in name.split(' ')) {
        final painter = TextPainter(
          text: TextSpan(
            text: word,
            style: style.copyWith(fontSize: size),
          ),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
          maxLines: 1,
        )..layout();
        if (painter.width > max) max = painter.width;
        painter.dispose();
      }
      return max;
    }

    final full = style.fontSize ?? nameSize;
    final atFull = widest(full);
    if (atFull <= width) return full;
    // Estimación proporcional; el espaciado entre letras no se achica con
    // la letra, así que se baja de a medio punto hasta que quepa.
    final min = full * minNameScale;
    var size = (full * width / atFull).floorToDouble();
    while (size > min && widest(size) > width) {
      size -= 0.5;
    }
    return size < min ? min : size;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // Se mide con el estilo efectivo (el heredado más el del nombre).
    final style = DefaultTextStyle.of(
      context,
    ).style.merge(AppText.strong(context, size: nameSize, color: c.onHeader));
    final size = fittedNameSize(
      club.name,
      style,
      MediaQuery.textScalerOf(context),
      width,
    );

    return SizedBox(
      width: width,
      child: Column(
        children: [
          ClubShield(
            club: club,
            size: AppSizes.matchShield,
            ringColor: c.onHeader,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            club.name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppText.strong(context, size: size, color: c.onHeader),
          ),
        ],
      ),
    );
  }
}

/// Pestaña "Resumen" / "Alineaciones": la elegida va invertida.
class _TabButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _TabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      side: BorderSide(
        color: selected ? c.inverse : c.borderStrong,
        width: 1.5,
      ),
    );

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? c.inverse : c.surface,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: AppSizes.touchTarget),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.strong(
                context,
                color: selected ? c.onInverse : c.text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Resumen: goles y tarjetas por minuto, total de tarjetas y árbitro.

class _Summary extends StatelessWidget {
  final Match match;

  /// El partido tiene papeleta (ver [PartidoPage.hasReport]).
  final bool report;

  /// Club en turno de la fecha (anota la papeleta).
  final Club? turno;

  const _Summary({
    required this.match,
    required this.report,
    required this.turno,
  });

  static String eventTitle(EventType type) => switch (type) {
    EventType.goal => 'Gol',
    EventType.yellow => 'Tarjeta amarilla',
    EventType.red => 'Tarjeta roja',
  };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final data = LeagueScope.of(context);

    if (!report) {
      return _Card(
        key: const ValueKey('resumen'),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.tight,
        ),
        child: _EmptyRow(text: PartidoPage.noReportText(match.status)),
      );
    }

    final events = [...match.events]
      ..sort((a, b) => a.minute.compareTo(b.minute));
    int count(EventType t) => events.where((e) => e.type == t).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Card(
          key: const ValueKey('resumen'),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.tight,
          ),
          child: events.isEmpty
              ? const _EmptyRow(text: PartidoPage.noEventsText)
              : Column(
                  children: [
                    for (final e in events)
                      _EventRow(
                        event: e,
                        player: data.player(e.playerId),
                        club: data.club(data.player(e.playerId)?.clubId),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: AppSpacing.card),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _Card(
                  key: const ValueKey('tarjetas'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.card,
                    vertical: AppSpacing.md,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('TARJETAS', style: AppText.cardEyebrow(context)),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.card,
                        runSpacing: AppSpacing.xs,
                        children: [
                          _CardCount(
                            label: 'Amarillas',
                            mark: const _Booking(
                              type: EventType.yellow,
                              width: 12,
                              height: 16,
                            ),
                            count: count(EventType.yellow),
                          ),
                          _CardCount(
                            label: 'Rojas',
                            mark: const _Booking(
                              type: EventType.red,
                              width: 12,
                              height: 16,
                            ),
                            count: count(EventType.red),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.gap),
              Expanded(
                child: _Card(
                  key: const ValueKey('arbitro'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.card,
                    vertical: AppSpacing.md,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('ÁRBITRO', style: AppText.cardEyebrow(context)),
                      const SizedBox(height: AppSpacing.sm),
                      // TODO(decisión): el mockup no dibuja una papeleta
                      // sin árbitro.
                      Text(
                        match.referee ?? 'Sin registro',
                        style: AppText.strong(context),
                      ),
                      if (turno != null) ...[
                        const SizedBox(height: AppSpacing.hairline),
                        Text(
                          'Turno: ${turno!.name}',
                          style: AppText.body(
                            context,
                            size: 11,
                            color: c.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EventRow extends StatelessWidget {
  final MatchEvent event;
  final Player? player;
  final Club? club;

  const _EventRow({
    required this.event,
    required this.player,
    required this.club,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final who = [?player?.name, ?club?.name].join(' · ');

    return Container(
      constraints: const BoxConstraints(minHeight: AppSizes.eventRow),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.divider)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: AppSizes.minuteColumn,
            child: Text(
              "${event.minute}'",
              style: AppText.heavy(context, size: 14),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          switch (event.type) {
            EventType.goal => const _Ball(size: 22, ring: 5),
            _ => Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              child: _Booking(type: event.type, width: 14, height: 19),
            ),
          },
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _Summary.eventTitle(event.type),
                  style: AppText.strong(context),
                ),
                if (who.isNotEmpty) Text(who, style: AppText.body(context)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Fila del resumen con un aviso (sin papeleta o sin goles ni tarjetas).
class _EmptyRow extends StatelessWidget {
  final String text;

  const _EmptyRow({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: AppSizes.eventRow),
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Text(text, style: AppText.muted(context, size: 14)),
    );
  }
}

class _CardCount extends StatelessWidget {
  final String label;
  final Widget mark;
  final int count;

  const _CardCount({
    required this.label,
    required this.mark,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label: $count',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          mark,
          const SizedBox(width: AppSpacing.tight),
          Text('$count', style: AppText.heavy(context, size: 18)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Alineaciones: los jugadores de cada club con sus goles y tarjetas.

class _Lineups extends StatelessWidget {
  final Match match;
  final Club home;
  final Club away;

  const _Lineups({required this.match, required this.home, required this.away});

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _LineupCard(
              key: const ValueKey('alineacion-local'),
              club: home,
              lineup: match.homeLineup,
              events: match.events,
            ),
          ),
          const SizedBox(width: AppSpacing.gap),
          Expanded(
            child: _LineupCard(
              key: const ValueKey('alineacion-visita'),
              club: away,
              lineup: match.awayLineup,
              events: match.events,
            ),
          ),
        ],
      ),
    );
  }
}

class _LineupCard extends StatelessWidget {
  final Club club;
  final List<String> lineup;
  final List<MatchEvent> events;

  List<Widget> _marks(String playerId) {
    final own = [
      for (final e in events)
        if (e.playerId == playerId) e,
    ];
    if (own.isEmpty) return const [SizedBox(width: AppSizes.lineupMark)];
    return [
      for (var i = 0; i < own.length; i++) ...[
        if (i > 0) const SizedBox(width: AppSpacing.xs),
        switch (own[i].type) {
          EventType.goal => const _Ball(
            size: 14,
            ring: 3,
            semanticLabel: 'Gol',
          ),
          final type => _Booking(
            type: type,
            width: AppSizes.lineupMark,
            height: 14,
            semanticLabel: _Summary.eventTitle(type),
          ),
        },
      ],
    ];
  }

  const _LineupCard({
    super.key,
    required this.club,
    required this.lineup,
    required this.events,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final data = LeagueScope.of(context);
    final players = [for (final id in lineup) ?data.player(id)]
      ..sort((a, b) => a.number.compareTo(b.number));

    return _Card(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(club.name, style: AppText.heavy(context, size: 12)),
          const SizedBox(height: AppSpacing.tight),
          if (players.isEmpty)
            Text(PartidoPage.noLineupText, style: AppText.muted(context))
          else
            for (final p in players)
              Container(
                constraints: const BoxConstraints(
                  minHeight: AppSizes.lineupRow,
                ),
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: c.divider)),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: AppSizes.numberColumn,
                      child: Text(
                        '${p.number}',
                        style: AppText.strong(
                          context,
                          size: 12,
                          color: c.textMuted,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        p.name,
                        style: AppText.muted(context, color: c.text),
                      ),
                    ),
                    // Un símbolo por gol o tarjeta, en el orden del partido, a
                    // 8 del nombre (`gap: 8px`). El hueco de la marca se
                    // reserva siempre: todos los nombres cortan igual.
                    const SizedBox(width: AppSpacing.sm),
                    ..._marks(p.id),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Piezas comunes.

class _Card extends StatelessWidget {
  final EdgeInsetsGeometry padding;
  final Widget child;

  const _Card({super.key, required this.padding, required this.child});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: child,
    );
  }
}

/// Balón del mockup: círculo negro con anillo amarillo.
class _Ball extends StatelessWidget {
  final double size;
  final double ring;

  /// Texto para el lector de pantalla; sin él, el ícono no se anuncia (en
  /// el resumen la fila ya dice "Gol").
  final String? semanticLabel;

  const _Ball({required this.size, required this.ring, this.semanticLabel});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return _IconSemantics(
      label: semanticLabel,
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(ring),
        decoration: BoxDecoration(color: c.brand, shape: BoxShape.circle),
        child: DecoratedBox(
          decoration: BoxDecoration(color: c.onBrand, shape: BoxShape.circle),
        ),
      ),
    );
  }
}

/// Tarjeta amarilla (con borde) o roja.
class _Booking extends StatelessWidget {
  final EventType type;
  final double width;
  final double height;

  /// Ver [_Ball.semanticLabel].
  final String? semanticLabel;

  const _Booking({
    required this.type,
    required this.width,
    required this.height,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final yellow = type == EventType.yellow;
    return _IconSemantics(
      label: semanticLabel,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: yellow ? c.cardYellow : c.cardRed,
          border: yellow ? Border.all(color: c.onBrand) : null,
          borderRadius: BorderRadius.circular(AppRadius.booking),
        ),
      ),
    );
  }
}

/// Ícono con texto para el lector de pantalla, o fuera de la semántica si
/// no lo lleva.
class _IconSemantics extends StatelessWidget {
  final String? label;
  final Widget child;

  const _IconSemantics({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    final label = this.label;
    if (label == null) return ExcludeSemantics(child: child);
    return Semantics(label: label, excludeSemantics: true, child: child);
  }
}

class _Message extends StatelessWidget {
  final String text;

  const _Message({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xxl,
        AppSpacing.xxxl,
        AppSpacing.xxl,
        0,
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AppText.muted(context, size: 14),
      ),
    );
  }
}
