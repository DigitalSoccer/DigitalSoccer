import 'package:flutter/material.dart';

import '../../core/session.dart';
import '../../core/theme.dart';
import '../../data/league_data.dart';
import '../../data/league_scope.dart';
import '../../data/match_sheet_store.dart';
import '../../data/models/match_sheet.dart';
import '../../shared/empty_notice.dart';
import '../../shared/error_notice.dart';
import '../../shared/fitted_name.dart';
import '../../shared/header_back_button.dart';
import '../../shared/info_notice.dart';
import '../../shared/pill_chips.dart';
import '../../shared/skeleton.dart';
import '../../shared/striped_header.dart';
import '../inicio/inicio_page.dart';
import 'turno_access.dart';
import 'turno_route.dart';

/// Papeletas de la fecha (mockup "Turno", aprobado sin cambios): cabecera
/// negra con franjas, "Volver", "PERFIL TURNO · FECHA n", el título, el club
/// en turno y el "Avance de carga" con su barra amarilla; una tarjeta por
/// partido con la hora, el día, los clubes y su estado (Enviada, Pendiente,
/// Suspendido) y el aviso amarillo del final.
///
/// Cambio pedido: bajo la cabecera, los mismos chips de serie de Partidos y
/// Clasificación; el avance es el de la serie elegida (sin contar los
/// suspendidos).
///
/// Quién edita y qué se abre lo decide [ScoresheetAccess] (la misma regla
/// de la papeleta digital). El fixture se pide al repositorio, como en
/// Partidos: esqueleto mientras llega, error con "Reintentar" y vacío. Si
/// los datos cambian (p. ej. al enviar una papeleta) se vuelve a pedir, así
/// la tarjeta pasa a "Enviada" y el avance se actualiza.
class TurnoPage extends StatefulWidget {
  const TurnoPage({super.key});

  /// Textos del mockup.
  static const String title = 'Papeletas de la fecha';
  static const String progressTitle = 'Avance de carga';
  static const String offlineNotice =
      'Puedes cargar sin señal; la papeleta se envía sola cuando vuelva la '
      'conexión. La directiva valida cada papeleta.';

  /// Aviso de que la fecha se puede llenar sin señal (etapa 6.2, maqueta
  /// "nuevas pantallas del turno"). Con los datos de muestra todo está en el
  /// teléfono desde el inicio.
  /// TODO(asociación): con la API real, la fecha se descarga antes con
  /// "Preparar la fecha" y aquí se muestra la hora de la descarga.
  static const String readyTitle = 'Lista para usar sin señal';
  static const String readyBody =
      'Los partidos y planteles de la fecha ya están en este teléfono.';

  /// Botón de la tarjeta de un partido pendiente (etapa 6.2).
  static const String startLabel = 'Empezar papeleta';
  static const String continueLabel = 'Continuar';

  /// En qué paso va la papeleta nueva de un partido, en palabras (etapa
  /// 6.2). `null`: aún no se empieza.
  static String stepLabel(MatchSheet? sheet) {
    if (sheet == null) return 'Sin empezar';
    switch (sheet.status) {
      case SheetStatus.draft:
        final missingStarters = Side.values
            .any((side) => sheet.startersOf(side) < MatchSheet.maxStarters);
        if (missingStarters) return 'Paso 1 de 4: faltan titulares';
        final missing = sheet.lineup.length - sheet.signedCount;
        if (missing == 0) return 'Paso 2 de 4: firmas listas';
        return 'Paso 2 de 4: falta${missing == 1 ? '' : 'n'} $missing '
            'firma${missing == 1 ? '' : 's'}';
      case SheetStatus.inPlay:
        return 'Paso 3 de 4: partido en juego';
      case SheetStatus.closed:
        return 'Paso 4 de 4: falta enviar';
      case SheetStatus.returned:
        return 'Devuelta para corregir';
      case SheetStatus.sent:
        return 'Se enviará cuando haya señal';
      case SheetStatus.validated:
        return 'Validada';
    }
  }

  /// Error al pedir el fixture.
  /// TODO(decisión): el mockup no dibuja el error; texto mínimo.
  static const String loadError = 'No pudimos cargar las papeletas.';

  /// Ancho máximo del contenido en pantallas anchas (igual que Inicio).
  static const double maxContentWidth = InicioPage.maxContentWidth;

  /// "PERFIL TURNO · FECHA 21" (mockup). Para el administrador, que ve la
  /// lista en solo lectura, "ADMINISTRACIÓN · FECHA 21".
  /// TODO(decisión): etiqueta del administrador (el mockup solo dibuja el
  /// turno).
  static String eyebrow(ScoresheetRole role, int round) => switch (role) {
    ScoresheetRole.turno => 'PERFIL TURNO · FECHA $round',
    ScoresheetRole.admin => 'ADMINISTRACIÓN · FECHA $round',
    ScoresheetRole.none => 'FECHA $round',
  };

  /// "Club en turno: A. Prat".
  /// TODO(decisión): fecha sin turno asignado ("Por asignar", como
  /// Partidos).
  static String turnoLine(Club? club) =>
      'Club en turno: ${club?.name ?? 'Por asignar'}';

  /// Perfil Turno cuyo club no está en turno en la fecha en carga (hoy no
  /// ocurre con los datos de muestra).
  /// TODO(asociación): acceso del turno. TODO(decisión): texto mínimo.
  static String outOfTurnNotice(int round) =>
      'Tu club no está en turno en la fecha $round: puedes ver las '
      'papeletas, pero no cargarlas.';

  /// Serie sin partidos en la fecha en carga.
  /// TODO(decisión): el mockup no dibuja este caso; texto mínimo.
  static const String emptyTitle = 'Sin partidos';
  static String emptyBody(Serie serie, int round) =>
      'No hay partidos de ${serie.name} en la fecha $round.';

  /// Etiqueta de estado de la papeleta de un partido (mockup).
  /// TODO(decisión): un partido "programado" en la fecha en carga (no
  /// ocurre con los datos de muestra) va como el suspendido, sin papeleta.
  static String statusLabel(MatchStatus status) => switch (status) {
    MatchStatus.pendingValidation || MatchStatus.finished => 'Enviada',
    MatchStatus.pendingReport => 'Pendiente',
    MatchStatus.suspended => 'Suspendido',
    MatchStatus.scheduled => 'Programado',
  };

  /// Serie con que abre: la primera (en el orden de los chips) con partidos
  /// pendientes de papeleta en la fecha en carga; si no hay, la primera.
  static Serie? initialSerie(LeagueData data) {
    if (data.series.isEmpty) return null;
    return data.series
            .where(
              (s) => data
                  .matchesOf(round: data.currentRound, serieId: s.id)
                  .any((m) => m.status == MatchStatus.pendingReport),
            )
            .firstOrNull ??
        data.series.first;
  }

  @override
  State<TurnoPage> createState() => _TurnoPageState();
}

enum _Status { loading, ready, error }

class _TurnoPageState extends State<TurnoPage> {
  String? _serieId;

  /// Datos con que se pidió el fixture: si cambian (papeleta enviada), se
  /// vuelve a pedir.
  LeagueData? _source;
  _Status _status = _Status.loading;
  List<Match> _matches = const [];
  int _request = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final data = LeagueScope.of(context);
    // Etapa 6.6: las papeletas que quedaron guardadas sin señal se mandan
    // solas al abrir (y al cambiar los datos).
    if (!identical(data, _source)) sendQueuedSheets(context);
    if (_serieId == null) {
      final serie = TurnoPage.initialSerie(data);
      if (serie == null) return;
      _serieId = serie.id;
      _source = data;
      _load();
    } else if (!identical(data, _source)) {
      _source = data;
      // Sin pasar por el esqueleto: la lista sigue a la vista hasta que
      // llega la nueva.
      _load(quiet: true);
    }
  }

  /// Pide el fixture de la serie elegida en la fecha en carga. Si llega al
  /// instante (datos en memoria) no pasa por el esqueleto. Una respuesta que
  /// llega después de cambiar de serie se descarta.
  void _load({bool quiet = false}) {
    final id = ++_request;
    var sync = true;
    void apply(VoidCallback change) {
      if (!mounted || id != _request) return;
      sync ? change() : setState(change);
    }

    if (!quiet || _status != _Status.ready) _status = _Status.loading;
    try {
      final data = LeagueScope.of(context);
      LeagueScope.repositoryOf(context)
          .fixture(data.currentRound, _serieId!)
          .then(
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

  void _retry() => setState(_load);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final data = LeagueScope.of(context);
    final session = SessionScope.of(context).session;
    final access = ScoresheetAccess.of(session, data);
    final roundNumber = data.currentRound;
    final round = data.round(roundNumber);
    final serie = data.serie(_serieId);

    Widget section(Widget child, EdgeInsetsGeometry padding) => _Constrained(
      child: Padding(padding: padding, child: child),
    );

    return Scaffold(
      backgroundColor: c.background,
      body: ListView(
        key: const PageStorageKey('turno'),
        padding: EdgeInsets.zero,
        children: [
          _Header(
            eyebrow: TurnoPage.eyebrow(access.role, roundNumber),
            turno: TurnoPage.turnoLine(data.club(round?.turnoClubId)),
            progress: serie == null
                ? null
                : data.scoresheetProgress(roundNumber, serie.id),
            onBack: () => Navigator.of(context).maybePop(),
          ),
          if (serie != null)
            _Constrained(
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.card),
                child: PillChips(
                  key: const ValueKey('turno-series'),
                  options: [for (final s in data.series) s.name],
                  selected: serie.name,
                  onSelected: (name) => _selectSerie(
                    data.series.firstWhere((s) => s.name == name).id,
                  ),
                ),
              ),
            ),
          if (access.canEdit)
            section(
              const _OfflineReady(key: ValueKey('turno-sin-senal')),
              const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.card,
                AppSpacing.screen,
                0,
              ),
            ),
          if (access.outOfTurn)
            section(
              InfoNotice(
                key: const ValueKey('turno-fuera-de-turno'),
                text: TurnoPage.outOfTurnNotice(roundNumber),
              ),
              const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.card,
                AppSpacing.screen,
                0,
              ),
            ),
          section(
            KeyedSubtree(
              key: const ValueKey('turno-lista'),
              child: _list(context, data, access, serie, roundNumber),
            ),
            const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.card,
              AppSpacing.screen,
              0,
            ),
          ),
          section(
            const InfoNotice(
              key: ValueKey('turno-aviso'),
              text: TurnoPage.offlineNotice,
            ),
            const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.card,
              AppSpacing.screen,
              AppSpacing.xxl,
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(
    BuildContext context,
    LeagueData data,
    ScoresheetAccess access,
    Serie? serie,
    int round,
  ) {
    if (serie == null) {
      // TODO(decisión): el mockup no dibuja la liga sin series.
      return const EmptyNotice(
        icon: Icons.event_busy_outlined,
        title: TurnoPage.emptyTitle,
        top: 0,
      );
    }
    switch (_status) {
      case _Status.loading:
        return const _ListSkeleton();
      case _Status.error:
        return ErrorNotice(
          message: TurnoPage.loadError,
          onRetry: _retry,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xxl,
            AppSpacing.lg,
            AppSpacing.xxl,
            0,
          ),
        );
      case _Status.ready:
        if (_matches.isEmpty) {
          return EmptyNotice(
            icon: Icons.event_busy_outlined,
            title: TurnoPage.emptyTitle,
            body: TurnoPage.emptyBody(serie, round),
            top: 0,
          );
        }
        final sheets = MatchSheetScope.maybeOf(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < _matches.length; i++) ...[
              if (i > 0) const SizedBox(height: AppSpacing.sm),
              _ScoresheetCard(
                key: ValueKey('papeleta-${_matches[i].id}'),
                match: _matches[i],
                home: data.club(_matches[i].homeId),
                away: data.club(_matches[i].awayId),
                sheet: sheets?.sheetOf(_matches[i].id),
                canFill: access.canFill(data, _matches[i]),
                onTap: access.canOpen(data, _matches[i])
                    ? () => openScoresheet(context, _matches[i].id)
                    : null,
                // Etapa 6.3: el botón abre la nueva papeleta mientras se
                // arman titulares y firmas; tocar la tarjeta sigue abriendo
                // la papeleta de la etapa 4 hasta que lleguen los pasos
                // Partido y Cierre (etapas 6.5 y 6.6).
                onStart: _opensLineup(sheets?.sheetOf(_matches[i].id))
                    ? () => openLineup(context, _matches[i].id)
                    : null,
              ),
            ],
          ],
        );
    }
  }
}

/// El botón de la tarjeta abre la nueva papeleta en su paso si aún no
/// empieza, va en titulares/firmas, el partido está en juego (etapa 6.5) o
/// falta enviarla (etapa 6.6).
bool _opensLineup(MatchSheet? sheet) =>
    sheet == null ||
    sheet.status == SheetStatus.draft ||
    sheet.status == SheetStatus.inPlay ||
    sheet.status == SheetStatus.closed;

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

// ---------------------------------------------------------------------------
// Cabecera negra (`padding: 12px 20px 22px 12px`).

class _Header extends StatelessWidget {
  final String eyebrow;
  final String turno;

  /// `null` si no hay serie elegida (liga sin series).
  final ScoresheetProgress? progress;
  final VoidCallback onBack;

  const _Header({
    required this.eyebrow,
    required this.turno,
    required this.progress,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    final progress = this.progress;
    return StripedHeader(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md + top,
        AppSpacing.xl,
        AppSpacing.turnoHeaderBottom,
      ),
      child: _Constrained(
        // Ancho completo: sin barra de avance (liga sin series) el texto
        // sigue alineado a la izquierda.
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HeaderBackButton(label: 'Volver', onTap: onBack),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      eyebrow,
                      style: AppText.eyebrow(context, color: c.brand),
                    ),
                    const SizedBox(height: AppSpacing.tight),
                    Semantics(
                      container: true,
                      header: true,
                      child: Text(
                        TurnoPage.title,
                        style: AppText.title(context, color: c.onHeader),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.tight),
                    Text(turno, style: AppText.turnoClub(context)),
                  ],
                ),
              ),
              if (progress != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    top: AppSpacing.lg,
                    start: AppSpacing.sm,
                  ),
                  child: _Progress(progress: progress),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Avance de carga" con "N de M" y la barra amarilla.
class _Progress extends StatelessWidget {
  final ScoresheetProgress progress;

  const _Progress({required this.progress});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.progressBar);
    return Semantics(
      key: const ValueKey('turno-avance'),
      container: true,
      label: '${TurnoPage.progressTitle}: $progress',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  TurnoPage.progressTitle,
                  style: AppText.progressLabel(context),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text('$progress', style: AppText.progressLabel(context)),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: radius,
            child: Container(
              height: AppSizes.progressBar,
              color: c.headerLine,
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(
                key: const ValueKey('turno-avance-barra'),
                widthFactor: progress.fraction.clamp(0, 1).toDouble(),
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.brand,
                    borderRadius: radius,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tarjeta de un partido (`padding: 12px 14px; min-height: 68px`).

class _ScoresheetCard extends StatelessWidget {
  final Match match;
  final Club? home;
  final Club? away;

  /// Papeleta nueva empezada en este teléfono (etapa 6), o `null`.
  final MatchSheet? sheet;

  /// Quien mira puede llenarla: un partido pendiente lleva el paso en que
  /// va y el botón "Empezar papeleta" o "Continuar" (etapa 6.2).
  final bool canFill;

  /// `null` si la tarjeta no abre la papeleta (suspendido, o pendiente
  /// para quien no puede llenarla).
  final VoidCallback? onTap;

  /// Botón "Empezar papeleta"/"Continuar" (etapa 6.3: abre la nueva
  /// papeleta). `null` = el mismo [onTap].
  final VoidCallback? onStart;

  const _ScoresheetCard({
    super.key,
    required this.match,
    required this.home,
    required this.away,
    required this.sheet,
    required this.canFill,
    required this.onTap,
    this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.lg);
    final homeName = home?.name ?? match.homeId;
    final awayName = away?.name ?? match.awayId;
    final status = TurnoPage.statusLabel(match.status);
    final noSheet =
        match.status == MatchStatus.suspended ||
        match.status == MatchStatus.scheduled;
    final scaler = MediaQuery.textScalerOf(context);
    // Etapa 6.2: el paso en palabras y el botón, solo en un pendiente que
    // quien mira puede llenar.
    final showStep = canFill && match.status == MatchStatus.pendingReport;
    final step = showStep ? TurnoPage.stepLabel(sheet) : null;
    final active = showStep && sheet != null;

    final label = [
      '${match.time}, ${match.saturday ? 'sábado' : 'domingo'}',
      '$homeName contra $awayName',
      status,
      ?step,
      // TODO(decisión): el mockup no dice qué anuncia el lector de pantalla.
      if (noSheet) 'No lleva papeleta',
    ].join('. ');

    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSizes.scoresheetRow),
      child: Padding(
        // El borde se dibuja por dentro: se suma para que el contenido quede
        // a 14 px de él, como en el mockup (`box-sizing: border-box`).
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.card + AppSizes.cardBorder,
          vertical: AppSpacing.md,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: AppSizes.scoresheetTimeColumn,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(match.time, style: AppText.scoresheetTime(context)),
                    Text(
                      match.saturday ? 'SÁB' : 'DOM',
                      style: AppText.scoresheetDay(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, names) {
                    Text name(String text) => Text(
                      text,
                      style: AppText.scoresheetTeam(
                        context,
                        size: fittedNameSize(
                          text,
                          AppText.scoresheetTeam(context),
                          scaler,
                          names.maxWidth,
                        ),
                      ),
                    );
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        name(homeName),
                        const SizedBox(height: AppSpacing.hairline),
                        name(awayName),
                        if (step != null) ...[
                          const SizedBox(height: AppSpacing.tight),
                          Text(
                            step,
                            key: const ValueKey('turno-paso'),
                            style: AppText.turnoStep(context),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth:
                      constraints.maxWidth * AppSizes.statusTagMaxFraction,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _StatusTag(status: match.status, label: status),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final body = showStep && onTap != null
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              content,
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.card + AppSizes.cardBorder,
                  0,
                  AppSpacing.card + AppSizes.cardBorder,
                  AppSpacing.md,
                ),
                child: FilledButton(
                  key: const ValueKey('turno-continuar'),
                  onPressed: onStart ?? onTap,
                  child: Text(
                    sheet == null
                        ? TurnoPage.startLabel
                        : TurnoPage.continueLabel,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          )
        : content;

    return Semantics(
      container: true,
      button: onTap != null,
      label: label,
      excludeSemantics: true,
      // La acción de toque va aquí: `excludeSemantics` descarta la del hijo.
      onTap: onTap,
      child: Material(
        color: c.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: active
              ? BorderSide(color: c.brand, width: AppSizes.turnoActiveBorder)
              : BorderSide(color: c.border, width: AppSizes.cardBorder),
        ),
        child: onTap == null ? body : InkWell(onTap: onTap, child: body),
      ),
    );
  }
}

/// Etiqueta de estado (`padding: 5px 10px; border-radius: 10px`): "Enviada"
/// negra con texto amarillo, "Pendiente" con borde negro y "Suspendido"
/// gris.
class _StatusTag extends StatelessWidget {
  final MatchStatus status;
  final String label;

  const _StatusTag({required this.status, required this.label});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (Color background, Color text, BoxBorder? border) = switch (status) {
      MatchStatus.pendingValidation || MatchStatus.finished => (
        c.blackCard,
        c.brand,
        AppBorders.blackCard(context),
      ),
      MatchStatus.pendingReport => (
        c.surface,
        c.text,
        Border.all(color: c.text, width: AppSizes.statusTagBorder),
      ),
      MatchStatus.suspended ||
      MatchStatus.scheduled => (c.surfaceMuted, c.textSoft, null),
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.statusTagX,
        vertical: AppSpacing.statusTagY,
      ),
      decoration: BoxDecoration(
        color: background,
        border: border,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: AppText.statusTag(context, color: text),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// "Lista para usar sin señal" (etapa 6.2).

class _OfflineReady extends StatelessWidget {
  const _OfflineReady({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      label: '${TurnoPage.readyTitle}. ${TurnoPage.readyBody}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.card,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: c.surface,
          border: Border.all(color: c.border, width: AppSizes.cardBorder),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.check_circle_outline_rounded,
              size: AppSizes.infoNoticeIcon,
              color: c.text,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    TurnoPage.readyTitle,
                    style: AppText.turnoReadyTitle(context),
                  ),
                  const SizedBox(height: AppSpacing.hairline),
                  Text(
                    TurnoPage.readyBody,
                    style: AppText.turnoReadyBody(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Esqueleto de la lista (el mockup reserva 8 tarjetas).

class _ListSkeleton extends StatelessWidget {
  const _ListSkeleton();

  static const int _rows = 8;

  @override
  Widget build(BuildContext context) {
    return Skeleton(
      child: Column(
        children: [
          for (var i = 0; i < _rows; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.sm),
            const SkeletonBox(
              height: AppSizes.scoresheetRow,
              radius: AppRadius.lg,
            ),
          ],
        ],
      ),
    );
  }
}
