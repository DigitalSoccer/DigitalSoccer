import 'package:flutter/material.dart';

import '../../core/session.dart';
import '../../core/theme.dart';
import '../../data/league_data.dart';
import '../../data/league_scope.dart';
import '../../shared/club_shield.dart';
import '../../shared/dashed_box.dart';
import '../../shared/fitted_name.dart';
import '../../shared/series_header.dart';
import '../../shared/skeleton.dart';
import '../club/club_route.dart';
import '../inicio/inicio_page.dart';

/// Pestaña Tabla (mockup "Tabla", aprobado sin cambios): chips de serie,
/// tabla de posiciones con las estadísticas básicas (V, E, D y puntos) y el
/// aviso de tabla vacía.
///
/// La tabla se CALCULA desde los resultados validados
/// (`LeagueData.standings`) y se pide al repositorio
/// (`LeagueRepository.standings`): con los datos de muestra llega al
/// instante; con la API oficial, mientras llega se ve el esqueleto (o el
/// error, con "Reintentar").
class TablaPage extends StatefulWidget {
  const TablaPage({super.key});

  /// Ancho máximo del contenido en pantallas anchas (igual que Inicio).
  static const double maxContentWidth = InicioPage.maxContentWidth;

  /// Pie de la tabla (texto del mockup).
  static const String legend =
      'V ganados · E empatados · D perdidos. Los clubes con igual puntaje '
      'comparten posición hasta aplicar el desempate del reglamento.';

  /// Un club sin resultados validados en la serie: el mockup lo muestra
  /// atenuado, con "–" en la posición y en V, E y D.
  /// TODO(decisión): el mockup atenúa a los clubes con 0 puntos; aquí se
  /// atenúa al que no ha jugado (`played == 0`), para que uno que jugó y
  /// perdió todo (El Tigre en Senior) muestre sus cifras.
  static bool withoutResults(StandingRow row) => row.played == 0;

  /// Aún no hay tabla: la serie no tiene clubes o ninguno tiene resultados
  /// ("Se completa automáticamente cuando el turno carga los primeros
  /// resultados").
  static bool isEmpty(List<StandingRow> rows) => rows.every(withoutResults);

  @override
  State<TablaPage> createState() => _TablaPageState();
}

enum _Status { loading, ready, error }

class _TablaPageState extends State<TablaPage> {
  String? _serieId;
  _Status _status = _Status.loading;
  List<StandingRow> _rows = const [];
  int _request = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_serieId != null) return;
    final data = LeagueScope.of(context);
    if (data.series.isEmpty) return;
    final session = SessionScope.of(context).session;
    // Serie de "tu equipo", igual que Inicio y Partidos (si no hay, Primera).
    _serieId = session == null
        ? (data.serie('primera') ?? data.series.first).id
        : InicioPage.serieFor(session, data).id;
    _load();
  }

  /// Pide la tabla de la serie elegida. Si llega al instante (datos en
  /// memoria) no pasa por el esqueleto. Una respuesta que llega después de
  /// cambiar de serie se descarta.
  void _load() {
    final id = ++_request;
    var sync = true;
    void apply(VoidCallback change) {
      if (!mounted || id != _request) return;
      sync ? change() : setState(change);
    }

    _status = _Status.loading;
    try {
      LeagueScope.repositoryOf(context).standings(_serieId!).then(
            (rows) => apply(() {
              _rows = rows;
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

  void _retry() => setState(_load);

  @override
  Widget build(BuildContext context) {
    final data = LeagueScope.of(context);
    final serie = data.serie(_serieId);
    final session = SessionScope.of(context).session;
    final ownClubId =
        session == null ? null : InicioPage.clubFor(session, data)?.id;

    final Widget content;
    if (serie == null) {
      // Liga sin series: el mismo aviso de tabla vacía del mockup.
      content = const _EmptyTable();
    } else {
      content = switch (_status) {
        _Status.loading => const _TableSkeleton(),
        _Status.error => _TableError(onRetry: _retry),
        _Status.ready when TablaPage.isEmpty(_rows) => const _EmptyTable(),
        _Status.ready => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StandingsTable(
                rows: _rows,
                ownClubId: ownClubId,
                onTap: (club) => openClubDetail(context, club),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                TablaPage.legend,
                style: AppText.body(context, height: AppText.paragraph),
              ),
            ],
          ),
      };
    }

    return Column(
      children: [
        SeriesHeader(
          title: 'Clasificación',
          subtitle: 'Campeonato ANFA Caupolicán',
          series: data.series,
          selected: serie,
          onSelect: _selectSerie,
          onSearch: () => announceTeamSearch(context),
          maxWidth: TablaPage.maxContentWidth,
        ),
        Expanded(
          child: ListView(
            key: const PageStorageKey('tabla'),
            padding: const EdgeInsets.only(
                top: AppSpacing.card, bottom: AppSpacing.xxl),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                      maxWidth: TablaPage.maxContentWidth),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.screen),
                    child: content,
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

// ---------------------------------------------------------------------------
// Tabla de posiciones.

/// Márgenes de las filas: los del mockup y, en tablas más angostas que la
/// del teléfono del mockup, unos compactos para que el nombre quepa.
class _Metrics {
  final double padding;
  final double gap;

  /// Columnas de V, E y D, y de puntos.
  final double stat;
  final double points;

  const _Metrics(this.padding, this.gap, this.stat, this.points);

  static const regular = _Metrics(
      AppSpacing.md, AppSpacing.gap, AppSizes.tableStat, AppSizes.tablePoints);
  static const compact = _Metrics(AppSpacing.sm, AppSpacing.tight,
      AppSizes.tableStatCompact, AppSizes.tablePointsCompact);

  static _Metrics of(double tableWidth) =>
      tableWidth < AppSizes.tableCompactBelow ? compact : regular;

  /// Ancho que queda para el nombre del club en una tabla de [inner] de
  /// ancho (sin el borde).
  double nameWidth(double inner) =>
      inner -
      2 * padding -
      AppSizes.tablePosition -
      AppSizes.tableShield -
      3 * stat -
      points -
      6 * gap;
}

/// Celda de ancho fijo y centrada; con letra grande la cifra se achica para
/// caber en vez de partirse.
class _Cell extends StatelessWidget {
  final double width;
  final Widget child;

  const _Cell({required this.width, required this.child});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: Center(
          child: FittedBox(fit: BoxFit.scaleDown, child: child),
        ),
      );
}

class _StandingsTable extends StatelessWidget {
  final List<StandingRow> rows;
  final String? ownClubId;
  final ValueChanged<Club> onTap;

  const _StandingsTable({
    required this.rows,
    required this.ownClubId,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LayoutBuilder(
      builder: (context, constraints) {
        final metrics = _Metrics.of(constraints.maxWidth);
        final nameWidth = metrics.nameWidth(
            constraints.maxWidth - 2 * AppSizes.cardBorder);
        // El nombre se mide con el estilo efectivo (heredado más el propio).
        final nameStyle = DefaultTextStyle.of(context)
            .style
            .merge(AppText.tableName(context));
        final scaler = MediaQuery.textScalerOf(context);

        return Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: c.surface,
            border: Border.all(color: c.border, width: AppSizes.cardBorder),
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _HeadRow(metrics: metrics),
              for (var i = 0; i < rows.length; i++)
                _Row(
                  key: ValueKey('tabla-${rows[i].club.id}'),
                  row: rows[i],
                  own: rows[i].club.id == ownClubId,
                  divider: i < rows.length - 1,
                  metrics: metrics,
                  nameSize: fittedNameSize(
                      rows[i].club.name, nameStyle, scaler, nameWidth),
                  onTap: () => onTap(rows[i].club),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Encabezado negro: #, CLUB, V, E, D y PTS (en amarillo).
class _HeadRow extends StatelessWidget {
  final _Metrics metrics;

  const _HeadRow({required this.metrics});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final gap = SizedBox(width: metrics.gap);
    Text label(String text, {Color? color}) =>
        Text(text, maxLines: 1, style: AppText.tableHead(context, color: color));

    // Las filas ya dicen qué es cada cifra a los lectores de pantalla.
    return ExcludeSemantics(
      child: Container(
        color: c.header,
        constraints: const BoxConstraints(minHeight: AppSizes.tableHead),
        padding: EdgeInsets.symmetric(horizontal: metrics.padding),
        child: Row(
          children: [
            _Cell(width: AppSizes.tablePosition, child: label('#')),
            gap,
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                    left: AppSizes.tableShield + metrics.gap),
                child: label('CLUB'),
              ),
            ),
            gap,
            _Cell(width: metrics.stat, child: label('V')),
            gap,
            _Cell(width: metrics.stat, child: label('E')),
            gap,
            _Cell(width: metrics.stat, child: label('D')),
            gap,
            _Cell(
              width: metrics.points,
              child: label('PTS', color: c.brand),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fila de un club. La del club propio va en amarillo suave; el líder lleva
/// su posición sobre amarillo; un club sin resultados va atenuado con "–".
class _Row extends StatelessWidget {
  final StandingRow row;
  final bool own;
  final bool divider;
  final _Metrics metrics;
  final double nameSize;
  final VoidCallback onTap;

  const _Row({
    super.key,
    required this.row,
    required this.own,
    required this.divider,
    required this.metrics,
    required this.nameSize,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final noResults = TablaPage.withoutResults(row);
    final leader = !noResults && row.position == 1;
    String figure(int value) => noResults ? '–' : '$value';
    final gap = SizedBox(width: metrics.gap);

    final position = Text(
      figure(row.position),
      maxLines: 1,
      style: AppText.tablePosition(context, color: leader ? c.onBrand : null),
    );

    Widget stat(int value) => _Cell(
          width: metrics.stat,
          child: Text(figure(value), maxLines: 1, style: AppText.tableStat(context)),
        );

    final content = Container(
      constraints: const BoxConstraints(minHeight: AppSizes.tableRow),
      padding: EdgeInsets.symmetric(horizontal: metrics.padding),
      decoration: BoxDecoration(
        border: divider ? Border(bottom: BorderSide(color: c.divider)) : null,
      ),
      child: Row(
        children: [
          SizedBox(
            width: AppSizes.tablePosition,
            child: leader
                ? DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.brand,
                      borderRadius: BorderRadius.circular(AppRadius.badge),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.hairline),
                      child: _Cell(
                          width: AppSizes.tablePosition, child: position),
                    ),
                  )
                : _Cell(width: AppSizes.tablePosition, child: position),
          ),
          gap,
          ClubShield(club: row.club, size: AppSizes.tableShield),
          gap,
          Expanded(
            child: Padding(
              // Un nombre en dos líneas ("Chiguayante Sur") no toca los
              // bordes de la fila.
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Text(
                row.club.name,
                style: AppText.tableName(context, size: nameSize),
              ),
            ),
          ),
          gap,
          stat(row.won),
          gap,
          stat(row.drawn),
          gap,
          stat(row.lost),
          gap,
          _Cell(
            width: metrics.points,
            child: Text(
              '${row.points}',
              maxLines: 1,
              style: AppText.tablePoints(context),
            ),
          ),
        ],
      ),
    );

    final label = [
      if (noResults)
        '${row.club.name}. Sin resultados. ${row.points} puntos'
      else
        'Posición ${row.position}. ${row.club.name}. '
            '${row.won} ganados, ${row.drawn} empatados, ${row.lost} '
            'perdidos. ${row.points} puntos',
      // La fila resaltada también se anuncia al lector de pantalla.
      // TODO(decisión): texto mínimo ("Tu equipo").
      if (own) 'Tu equipo',
    ].join('. ');

    final tile = Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        type: own ? MaterialType.canvas : MaterialType.transparency,
        color: own ? c.ownTeam : null,
        child: InkWell(onTap: onTap, child: content),
      ),
    );

    return noResults ? Opacity(opacity: AppOpacity.dimmed, child: tile) : tile;
  }
}

// ---------------------------------------------------------------------------
// Esqueleto, vacío y error.

/// Esqueleto de la tabla: el encabezado y filas con posición, escudo,
/// nombre y cifras.
class _TableSkeleton extends StatelessWidget {
  const _TableSkeleton();

  static const int _rows = 10;

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(width: AppSpacing.gap);
    return Skeleton(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SkeletonBox(height: AppSizes.tableHead, radius: AppRadius.lg),
          for (var i = 0; i < _rows; i++)
            const SizedBox(
              height: AppSizes.tableRow,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Row(
                  children: [
                    SkeletonBox(width: AppSizes.tablePosition),
                    gap,
                    SkeletonBox(
                      width: AppSizes.tableShield,
                      height: AppSizes.tableShield,
                      radius: AppSizes.tableShield / 2,
                    ),
                    gap,
                    Expanded(child: SkeletonBox()),
                    gap,
                    SkeletonBox(
                      width: 3 * AppSizes.tableStat + 2 * AppSpacing.gap,
                    ),
                    gap,
                    SkeletonBox(width: AppSizes.tablePoints),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// "Aún no hay tabla para esta serie" (texto y diseño del mockup).
class _EmptyTable extends StatelessWidget {
  const _EmptyTable();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.emptyTop),
      child: DashedBox(
        color: c.surface,
        borderColor: c.borderStrong,
        radius: AppRadius.lg,
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xxl, vertical: AppSpacing.xxxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: AppSizes.emptyCircle,
                height: AppSizes.emptyCircle,
                decoration:
                    BoxDecoration(color: c.brandSoft, shape: BoxShape.circle),
                child: Icon(
                  Icons.bar_chart_rounded,
                  size: AppSizes.emptyIcon,
                  color: c.text,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.card),
            Text(
              'Aún no hay tabla para esta serie',
              textAlign: TextAlign.center,
              style: AppText.emptyTitle(context),
            ),
            const SizedBox(height: AppSpacing.tight),
            Text(
              'Se completa automáticamente cuando el turno carga los '
              'primeros resultados.',
              textAlign: TextAlign.center,
              style: AppText.emptyBody(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _TableError extends StatelessWidget {
  final VoidCallback onRetry;

  const _TableError({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // TODO(decisión): el mockup no dibuja el error; texto mínimo, con el
    // mismo diseño que el error de Partidos.
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.sm, AppSpacing.xxxl, AppSpacing.sm, 0),
      child: Column(
        children: [
          Icon(Icons.cloud_off_rounded,
              size: AppSizes.noticeIcon, color: c.textMuted),
          const SizedBox(height: AppSpacing.md),
          Text(
            'No pudimos cargar la tabla.',
            textAlign: TextAlign.center,
            style: AppText.strong(context, size: 15),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(onPressed: onRetry, child: const Text('Reintentar')),
        ],
      ),
    );
  }
}
