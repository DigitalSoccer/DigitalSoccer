import 'package:flutter/material.dart';

import '../../core/session.dart';
import '../../core/theme.dart';
import '../../data/league_data.dart';
import '../../data/league_scope.dart';
import '../../shared/club_shield.dart';
import '../../shared/error_notice.dart';
import '../../shared/round_icon_button.dart';
import '../../shared/series_header.dart';
import '../../shared/skeleton.dart';
import '../equipos/equipos_page.dart';
import '../inicio/inicio_page.dart';
import '../partido/partido_page.dart';

/// Abre el detalle de un partido. Es el ÚNICO punto de navegación al detalle.
/// Usa el navegador más cercano: dentro de la app, el de la pestaña
/// Partidos, así la barra inferior sigue a la vista (como en el mockup).
void openMatchDetail(BuildContext context, Match match) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => PartidoPage(match: match)),
  );
}

const _weekdays = [
  'lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo',
];
const _months = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto',
  'septiembre', 'octubre', 'noviembre', 'diciembre',
];

String _capitalize(String s) => s[0].toUpperCase() + s.substring(1);

/// Pestaña Partidos (mockup "Partidos"): chips de serie, navegación por
/// fecha, el club en turno y el fixture de la fecha.
///
/// Cambio pedido (observaciones de Diego): sábado y domingo se separan con
/// una cabecera de día fija ("Sábado 14 de noviembre") que queda arriba
/// mientras se desplazan los partidos de ese día.
///
/// El fixture se pide al repositorio (`LeagueRepository.fixture`): con los
/// datos de muestra llega al instante; con la API oficial, mientras llega se
/// ve el esqueleto (o el error, con "Reintentar").
class PartidosPage extends StatefulWidget {
  const PartidosPage({super.key});

  /// Ancho máximo del contenido en pantallas anchas (igual que Inicio).
  static const double maxContentWidth = InicioPage.maxContentWidth;

  /// Error al pedir el fixture.
  /// TODO(decisión): el mockup no dibuja el error; texto mínimo.
  static const String loadError = 'No pudimos cargar los partidos.';

  /// Fecha con que abre la pantalla: la próxima a jugarse (la misma del
  /// "Próximo partido" de Inicio); si ya no quedan, la última.
  /// TODO(decisión): el mockup no dice qué fecha se abre por defecto.
  static int initialRound(LeagueData data) {
    final numbers = _roundNumbers(data);
    return numbers.where((n) => n >= data.nextRound).firstOrNull ??
        numbers.last;
  }

  /// Fecha anterior que existe (las fechas pueden no ser correlativas).
  static int? previousRound(LeagueData data, int current) =>
      _roundNumbers(data).where((n) => n < current).lastOrNull;

  /// Fecha siguiente que existe.
  static int? followingRound(LeagueData data, int current) =>
      _roundNumbers(data).where((n) => n > current).firstOrNull;

  static List<int> _roundNumbers(LeagueData data) =>
      [for (final r in data.rounds) r.number]..sort();

  /// "Sáb 24 y dom 25 de octubre" (o con los dos meses si cambia).
  static String roundDates(Round round) {
    final sat = round.saturday, sun = round.sunday;
    final satMonth = _months[sat.month - 1];
    final sunMonth = _months[sun.month - 1];
    return sat.month == sun.month
        ? 'Sáb ${sat.day} y dom ${sun.day} de $sunMonth'
        : 'Sáb ${sat.day} de $satMonth y dom ${sun.day} de $sunMonth';
  }

  /// "Sábado 14 de noviembre".
  static String dayLabel(DateTime d) =>
      '${_capitalize(_weekdays[d.weekday - 1])} ${d.day} de '
      '${_months[d.month - 1]}';

  @override
  State<PartidosPage> createState() => _PartidosPageState();
}

enum _Status { loading, ready, error }

class _PartidosPageState extends State<PartidosPage> {
  String? _serieId;
  int? _round;
  _Status _status = _Status.loading;
  List<Match> _matches = const [];
  int _request = 0;

  /// Datos con que se pidió el fixture: si cambian (p. ej. al enviar una
  /// papeleta) se vuelve a pedir, así la tarjeta no queda con el estado
  /// viejo.
  LeagueData? _source;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final data = LeagueScope.of(context);
    if (_serieId != null) {
      if (!identical(data, _source)) {
        _source = data;
        // Sin pasar por el esqueleto: la lista sigue a la vista hasta que
        // llega la nueva.
        _load(quiet: true);
      }
      return;
    }
    final session = SessionScope.of(context).session;
    if (data.series.isEmpty || data.rounds.isEmpty) return;
    // Serie de "tu equipo", igual que Inicio (si no hay, Primera).
    _serieId = session == null
        ? (data.serie('primera') ?? data.series.first).id
        : InicioPage.serieFor(session, data).id;
    _round = PartidosPage.initialRound(data);
    _source = data;
    _load();
  }

  /// Pide el fixture de la serie y fecha elegidas. Si llega al instante
  /// (datos en memoria) no pasa por el esqueleto. Una respuesta que llega
  /// después de cambiar de serie o de fecha se descarta. Con [quiet] (los
  /// datos cambiaron) la lista ya mostrada sigue a la vista mientras llega
  /// la nueva.
  void _load({bool quiet = false}) {
    final id = ++_request;
    var sync = true;
    void apply(VoidCallback change) {
      if (!mounted || id != _request) return;
      sync ? change() : setState(change);
    }

    if (!quiet || _status != _Status.ready) _status = _Status.loading;
    try {
      LeagueScope.repositoryOf(context).fixture(_round!, _serieId!).then(
            (matches) => apply(() {
              _matches = matches;
              _status = _Status.ready;
            }),
            onError: (Object _) => apply(() => _status = _Status.error),
          );
    } catch (_) {
      // Un error al pedir (antes de tener la respuesta) también se avisa.
      _status = _Status.error;
    }
    sync = false;
  }

  void _selectSerie(String serieId) {
    if (serieId == _serieId) return;
    setState(() {
      _serieId = serieId;
      _load();
    });
  }

  void _goToRound(int round) => setState(() {
        _round = round;
        _load();
      });

  void _retry() => setState(_load);

  @override
  Widget build(BuildContext context) {
    final data = LeagueScope.of(context);
    final serie = data.serie(_serieId);
    final round = data.round(_round ?? -1);

    final header = SeriesHeader(
      title: 'Partidos',
      series: data.series,
      selected: serie,
      onSelect: _selectSerie,
      onSearch: () => openTeamSearch(context),
      maxWidth: PartidosPage.maxContentWidth,
    );

    if (serie == null || round == null) {
      // TODO(decisión): el mockup no dibuja la liga sin fechas ni series.
      return Column(
        children: [
          header,
          const Expanded(
            child: _Message(text: 'Aún no hay fechas programadas.'),
          ),
        ],
      );
    }

    final session = SessionScope.of(context).session;
    final ownClubId =
        session == null ? null : InicioPage.clubFor(session, data)?.id;
    final previous = PartidosPage.previousRound(data, round.number);
    final following = PartidosPage.followingRound(data, round.number);

    return Column(
      children: [
        header,
        Expanded(
          child: CustomScrollView(
            key: const PageStorageKey('partidos'),
            slivers: [
              _CenteredSlivers(
                maxWidth: PartidosPage.maxContentWidth,
                sliver: SliverMainAxisGroup(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                          AppSpacing.screen, AppSpacing.card, AppSpacing.screen, 0),
                      sliver: SliverToBoxAdapter(
                        child: _RoundNav(
                          round: round,
                          onPrevious: previous == null
                              ? null
                              : () => _goToRound(previous),
                          onNext: following == null
                              ? null
                              : () => _goToRound(following),
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(AppSpacing.screen,
                          AppSpacing.md, AppSpacing.screen, 6),
                      sliver: SliverToBoxAdapter(
                        child: _TurnoCard(club: data.club(round.turnoClubId)),
                      ),
                    ),
                    ..._fixture(context, data, serie, round, ownClubId),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: AppSpacing.xxl),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _fixture(
    BuildContext context,
    LeagueData data,
    Serie serie,
    Round round,
    String? ownClubId,
  ) {
    switch (_status) {
      case _Status.loading:
        return const [SliverToBoxAdapter(child: _FixtureSkeleton())];
      case _Status.error:
        return [
          SliverToBoxAdapter(
            child: ErrorNotice(
                message: PartidosPage.loadError, onRetry: _retry),
          ),
        ];
      case _Status.ready:
        if (_matches.isEmpty) {
          // TODO(decisión): el mockup no dibuja una fecha sin partidos.
          return [
            SliverToBoxAdapter(
              child: _Message(
                text: 'No hay partidos de ${serie.name} en la fecha '
                    '${round.number}.',
              ),
            ),
          ];
        }
        return [
          for (final saturday in [true, false])
            if (_matches.any((m) => m.saturday == saturday))
              SliverMainAxisGroup(
                slivers: [
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _DayHeaderDelegate(
                      label: PartidosPage.dayLabel(
                          saturday ? round.saturday : round.sunday),
                      textScaler: MediaQuery.textScalerOf(context),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.screen),
                    sliver: SliverList.list(
                      children: [
                        for (final m in _matches)
                          if (m.saturday == saturday)
                            Padding(
                              padding:
                                  const EdgeInsets.only(bottom: AppSpacing.sm),
                              child: _MatchCard(
                                match: m,
                                home: data.club(m.homeId)!,
                                away: data.club(m.awayId)!,
                                own: ownClubId != null && m.involves(ownClubId),
                                onTap: () => openMatchDetail(context, m),
                              ),
                            ),
                      ],
                    ),
                  ),
                ],
              ),
        ];
    }
  }
}

/// Centra los slivers con un ancho máximo (pantallas anchas).
class _CenteredSlivers extends StatelessWidget {
  final double maxWidth;
  final Widget sliver;

  const _CenteredSlivers({required this.maxWidth, required this.sliver});

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final side = (constraints.crossAxisExtent - maxWidth) / 2;
        return SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: side > 0 ? side : 0),
          sliver: sliver,
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Fecha y turno.

class _RoundNav extends StatelessWidget {
  final Round round;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  const _RoundNav({
    required this.round,
    required this.onPrevious,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        RoundIconButton(
          icon: Icons.chevron_left_rounded,
          label: 'Fecha anterior',
          onTap: onPrevious,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            children: [
              Text(
                'Fecha ${round.number}',
                textAlign: TextAlign.center,
                style: AppText.section(context),
              ),
              Text(
                PartidosPage.roundDates(round),
                textAlign: TextAlign.center,
                style: AppText.muted(context),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        RoundIconButton(
          icon: Icons.chevron_right_rounded,
          label: 'Fecha siguiente',
          onTap: onNext,
        ),
      ],
    );
  }
}

/// "TURNO DE LA FECHA": el club que descansa y anota los resultados.
class _TurnoCard extends StatelessWidget {
  /// `null` si la fecha aún no tiene turno asignado.
  final Club? club;

  const _TurnoCard({required this.club});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final club = this.club;

    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg, vertical: AppSpacing.card),
      decoration: BoxDecoration(
        color: c.blackCard,
        border: Border.all(color: c.blackCardBorder),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: c.brand, shape: BoxShape.circle),
            child: Icon(Icons.assignment_outlined, size: 22, color: c.onBrand),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TURNO DE LA FECHA',
                  style: AppText.eyebrow(context, color: c.brand),
                ),
                const SizedBox(height: 2),
                // TODO(decisión): el mockup no dibuja una fecha sin turno
                // asignado (fechas 31–34 de los datos de muestra).
                Text(
                  club?.name ?? 'Por asignar',
                  style: AppText.heavy(context, color: c.onHeader),
                ),
                if (club != null) ...[
                  const SizedBox(height: 1),
                  Text(
                    'Descansa y anota los resultados',
                    style: AppText.body(context, color: c.onHeaderMuted),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Cabecera de día fija (cambio pedido).

class _DayHeaderDelegate extends SliverPersistentHeaderDelegate {
  final String label;
  final TextScaler textScaler;

  _DayHeaderDelegate({required this.label, required this.textScaler});

  static const double _top = 18;
  static const double _bottom = AppSpacing.sm;

  /// Alto fijo: márgenes del mockup más una línea de texto (respeta el
  /// tamaño de letra del teléfono) y la línea inferior.
  double get _extent =>
      _top +
      _bottom +
      textScaler.scale(AppText.dayLabelSize) * AppText.dayLabelHeight +
      1;

  @override
  double get minExtent => _extent;

  @override
  double get maxExtent => _extent;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    final c = context.colors;
    // Fijo sobre los partidos: una línea lo separa de lo que pasa debajo.
    final pinned = overlapsContent || shrinkOffset > 0;
    return Semantics(
      header: true,
      label: label,
      excludeSemantics: true,
      child: Container(
        alignment: Alignment.bottomLeft,
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl, _top, AppSpacing.xl, _bottom),
        decoration: BoxDecoration(
          color: c.background,
          border: Border(
            bottom: BorderSide(
              color: pinned ? c.border : c.background,
            ),
          ),
        ),
        child: Text(
          label.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.dayLabel(context),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_DayHeaderDelegate oldDelegate) =>
      oldDelegate.label != label || oldDelegate.textScaler != textScaler;
}

// ---------------------------------------------------------------------------
// Tarjeta de partido.

class _MatchCard extends StatelessWidget {
  final Match match;
  final Club home;
  final Club away;

  /// Partido del club propio: franja amarilla a la izquierda.
  final bool own;
  final VoidCallback onTap;

  const _MatchCard({
    required this.match,
    required this.home,
    required this.away,
    required this.own,
    required this.onTap,
  });

  /// Ancho de la franja del club propio (`border-left: 5px`).
  static const double _ownStripe = 5;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final suspended = match.status == MatchStatus.suspended;
    final radius = BorderRadius.circular(AppRadius.lg);

    Widget team(Club club) => Row(
          children: [
            ClubShield(club: club, size: 28),
            const SizedBox(width: AppSpacing.gap),
            Expanded(
              child: Text(
                club.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.strong(context),
              ),
            ),
          ],
        );

    // TODO(decisión): el mockup solo dibuja la hora; en fechas ya jugadas no
    // se muestra el marcador (queda para el detalle del partido).
    final content = Padding(
      padding: EdgeInsets.fromLTRB(
        own ? AppSpacing.card + _ownStripe - 1 : AppSpacing.card,
        AppSpacing.card,
        AppSpacing.card,
        AppSpacing.card,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Text(match.time, style: AppText.number(context, size: 16)),
          ),
          const SizedBox(width: AppSpacing.gap),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                team(home),
                const SizedBox(height: AppSpacing.sm),
                team(away),
                if (match.field.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(match.field, style: AppText.muted(context, size: 11)),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.gap),
          if (suspended)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: c.blackCard,
                border: Border.all(color: c.blackCardBorder),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Text(
                'Suspendido',
                style: AppText.heavy(context, size: 11, color: c.brand),
              ),
            )
          else
            Icon(Icons.chevron_right_rounded, size: 20, color: c.textMuted),
        ],
      ),
    );

    final label = [
      match.time,
      '${home.name} contra ${away.name}',
      if (match.field.isNotEmpty) match.field,
      if (suspended) 'Suspendido',
    ].join('. ');

    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      // La acción de toque va aquí: `excludeSemantics` descarta la del hijo.
      onTap: onTap,
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            Material(
              color: c.surface,
              shape: RoundedRectangleBorder(
                borderRadius: radius,
                side: BorderSide(color: c.border),
              ),
              child: InkWell(onTap: onTap, child: content),
            ),
            if (own)
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: _ownStripe,
                child: IgnorePointer(child: ColoredBox(color: c.brand)),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Esqueleto, error y vacío.

/// Esqueleto del fixture: una cabecera de día y tarjetas de partido.
class _FixtureSkeleton extends StatelessWidget {
  const _FixtureSkeleton();

  @override
  Widget build(BuildContext context) {
    return Skeleton(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(
                  AppSpacing.xs, 18, AppSpacing.xs, AppSpacing.sm),
              child: SkeletonBox(width: 170, height: 15),
            ),
            for (var i = 0; i < 4; i++)
              const Padding(
                padding: EdgeInsets.only(bottom: AppSpacing.sm),
                child: SkeletonBox(height: 112, radius: AppRadius.lg),
              ),
          ],
        ),
      ),
    );
  }
}


class _Message extends StatelessWidget {
  final String text;

  const _Message({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.xxl, AppSpacing.xxxl, AppSpacing.xxl, 0),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AppText.muted(context, size: 14),
      ),
    );
  }
}
