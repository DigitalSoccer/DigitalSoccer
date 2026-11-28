import 'package:flutter/material.dart';

import '../../core/session.dart';
import '../../core/theme.dart';
import '../../data/league_data.dart';
import '../../data/league_scope.dart';
import '../../shared/date_format.dart';
import '../../shared/empty_notice.dart';
import '../../shared/info_notice.dart';
import '../inicio/inicio_page.dart';
import '../turno/turno_access.dart';
import 'papeleta_draft.dart';
import 'papeleta_parts.dart';

/// Papeleta digital (mockup "Papeleta", aprobado sin cambios): cabecera
/// negra con "Volver", "Papeleta digital · Fecha n", los escudos, el
/// marcador grande y el día y la hora; "MARCADOR FINAL" con − y + por
/// equipo; ÁRBITRO y TURNO; "Alineación y tarjetas" con una pestaña por
/// equipo y una fila por jugador (ASIST., GOLES, AMAR., ROJA); el informe
/// arbitral y, abajo, "Enviar papeleta" o la barra negra "Papeleta
/// enviada".
///
/// - **Quién llena**: solo quien puede según [ScoresheetAccess.canFill] (la
///   misma regla de "Papeletas de la fecha"). Los demás (administrador,
///   turno fuera de turno) ven las enviadas en solo lectura.
/// - **Enviada** (por validar) o **validada**: solo lectura, con los datos de
///   [LeagueData.scoresheet] y la barra de abajo.
/// - **Borrador** en memoria por partido ([ScoresheetDraft]): sobrevive a
///   salir y volver; se borra al enviar, al cerrar sesión o al cambiar de
///   perfil. Salir sin enviar no pide confirmación.
/// - **Enviar** es la única acción con confirmación de la app (es
///   irreversible). Los goles por jugador que no suman el marcador solo se
///   avisan, no bloquean.
class PapeletaPage extends StatefulWidget {
  final String matchId;

  const PapeletaPage({super.key, required this.matchId});

  /// Textos del mockup.
  static const String title = 'Papeleta digital';
  static String headerTitle(int round) => '$title · Fecha $round';
  static const String backLabel = 'Volver a la lista del turno';
  static const String scoreTitle = 'MARCADOR FINAL';
  static String minusLabel(String club) => 'Quitar gol a $club';
  static String plusLabel(String club) => 'Sumar gol a $club';
  static const String refereeTitle = 'ÁRBITRO';
  static const String turnoTitle = 'TURNO';
  static const String lineupTitle = 'Alineación y tarjetas';
  static String presentCount(int present, int total) =>
      '$present de $total presentes';
  static const List<String> lineupHeads = ['ASIST.', 'GOLES', 'AMAR.', 'ROJA'];
  static const String presentLabel = 'Asistencia';
  static const String goalLabel = 'Sumar gol';
  static const String yellowLabel = 'Tarjeta amarilla';
  static const String redLabel = 'Tarjeta roja';
  static const String reportTitle =
      'Informe arbitral y conductas antirreglamentarias';
  static const String reportHint = 'Escribe aquí lo ocurrido, si corresponde';
  static const String sendLabel = 'Enviar papeleta';
  static const String sentTitle = 'Papeleta enviada';
  static const String sentBody =
      'Queda pendiente de validación de la directiva';
  static const String sentBack = 'Volver';

  /// Partido sin árbitro registrado (como el detalle del partido).
  static const String noReferee = 'Sin registro';

  /// Fecha sin club en turno asignado (como "Papeletas de la fecha").
  /// TODO(decisión): texto mínimo.
  static const String noTurno = 'Por asignar';

  /// Papeleta ya validada por la directiva (la abre el administrador desde
  /// la lista). TODO(decisión): el mockup solo dibuja "Papeleta enviada".
  static const String validatedTitle = 'Papeleta validada';
  static const String validatedBody = 'La directiva ya la validó';

  /// Papeleta enviada sin informe (solo lectura).
  /// TODO(decisión): el mockup no dibuja este caso; texto mínimo.
  static const String noReport = 'Sin informe';

  /// Club sin jugadores inscritos en la serie.
  /// TODO(decisión): el mockup no dibuja este caso; texto mínimo.
  static const String emptyRoster = 'Sin jugadores inscritos';

  /// Mientras se envía (botón deshabilitado con indicador).
  /// TODO(decisión): el mockup no dibuja el estado intermedio.
  static const String sending = 'Enviando…';

  /// Confirmación del envío (la única de la app: es irreversible).
  /// TODO(decisión): el mockup no la dibuja; textos mínimos.
  static const String confirmTitle = '¿Enviar papeleta?';
  static const String confirmBody =
      'Una vez enviada no se puede modificar. Queda pendiente de validación '
      'de la directiva.';
  static const String confirmCancel = 'Cancelar';
  static const String confirmSend = 'Enviar';

  /// Resumen del marcador en la confirmación: "Bdo. O'Higgins 2 – 1 Unión
  /// Angamos".
  static String scoreSummary(String home, int h, int a, String away) =>
      '$home $h – $a $away';

  /// Un envío que falla sin mensaje propio del repositorio (los rechazos,
  /// [ScoresheetRejected], muestran el suyo).
  /// TODO(decisión): texto mínimo.
  static const String sendError =
      'No pudimos enviar la papeleta. Inténtalo de nuevo.';

  /// Avisos en lugar del formulario (no se llega a ellos desde la lista).
  /// TODO(decisión): textos mínimos.
  static const String notFound = 'No encontramos este partido.';
  static const String suspendedNotice =
      'El partido está suspendido: no lleva papeleta.';
  static const String scheduledNotice = 'Este partido aún no se juega.';
  static const String notSentNotice =
      'La papeleta de este partido aún no se envía.';

  /// Ancho máximo del contenido en pantallas anchas (igual que Inicio).
  static const double maxContentWidth = InicioPage.maxContentWidth;

  /// "Sáb 24 oct · 16:00": día y fecha del partido y su hora. Sin la fecha
  /// (no debería pasar), solo la hora.
  static String dateLine(LeagueData data, Match match) {
    final round = data.round(match.round);
    if (round == null) return match.time;
    final day = match.saturday ? round.saturday : round.sunday;
    return '${shortDate(day)} · ${match.time}';
  }

  @override
  State<PapeletaPage> createState() => _PapeletaPageState();
}

class _PapeletaPageState extends State<PapeletaPage> {
  final _report = TextEditingController();
  final _reportFocus = FocusNode(debugLabel: 'Informe arbitral');

  /// Borrador del partido; `null` mientras no se puede llenar.
  ScoresheetDraft? _draft;
  bool _started = false;

  /// Envío en curso (también uno empezado antes de volver a abrirla).
  bool _sending = false;

  /// La confirmación está abierta: no se abre otra.
  bool _confirming = false;

  /// Mensaje del último envío fallido cuando no hay borrador (el normal va
  /// en el borrador, [ScoresheetDraft.sendError], así sobrevive a salir y
  /// volver).
  String? _error;

  /// Pestaña elegida en solo lectura (al llenar va en el borrador).
  bool _showingAway = false;

  /// La papeleta se pudo llenar en esta pantalla: si pasa a enviada, la
  /// barra "Papeleta enviada" se anuncia (región viva). Al abrir una ya
  /// enviada, no.
  bool _wasEditable = false;

  /// Se cerró la sesión: la ruta se está cerrando.
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _report.addListener(() => _draft?.report = _report.text);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final data = LeagueScope.of(context);
    final session = SessionScope.of(context);
    if (session.session == null) {
      // Sin sesión no hay nada que mostrar: se cierra la papeleta.
      if (!_closing) {
        _closing = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.of(context).maybePop();
        });
      }
      return;
    }
    final match = data.match(widget.matchId);
    if (match != null &&
        match.status == MatchStatus.pendingReport &&
        ScoresheetAccess.of(session.session, data).canFill(data, match)) {
      _wasEditable = true;
      // El de la sesión: uno nuevo si la sesión descartó el anterior (p. ej.
      // al cambiar de perfil).
      final draft = ScoresheetDraft.of(session, widget.matchId);
      if (!identical(draft, _draft)) {
        _draft = draft;
        if (_report.text != draft.report) _report.text = draft.report;
      }
    }
    if (!_started) {
      _started = true;
      // Se salió y se volvió a abrir mientras se enviaba: retoma el envío.
      final pending = LeagueScope.repositoryOf(context)
          .scoresheetSubmission(widget.matchId);
      if (pending != null) _track(pending, rebuild: false);
    }
  }

  @override
  void dispose() {
    _report.dispose();
    _reportFocus.dispose();
    super.dispose();
  }

  /// Sigue un envío: deshabilita el formulario hasta que termine. Si se
  /// envía, descarta el borrador (aunque la pantalla ya se haya cerrado) y
  /// la pantalla pasa sola a solo lectura (los datos nuevos llegan por
  /// [LeagueScope]); si falla, guarda el mensaje en el borrador (se ve
  /// aunque se haya salido y vuelto) y deja reintentar.
  void _track(Future<void> submission, {bool rebuild = true}) {
    final session = SessionScope.of(context);
    final draft = _draft;
    void start() {
      _sending = true;
      _error = null;
      draft?.sendError = null;
    }

    rebuild ? setState(start) : start();
    submission.then(
      (_) {
        session.discardDraft(ScoresheetDraft.keyOf(widget.matchId));
        if (mounted) setState(() => _sending = false);
      },
      onError: (Object error) {
        final message = error is ScoresheetRejected
            ? error.message
            : PapeletaPage.sendError;
        draft?.sendError = message;
        if (!mounted) return;
        setState(() {
          _sending = false;
          if (draft == null) _error = message;
        });
      },
    );
  }

  /// "Enviar papeleta": pide confirmación con el resumen (marcador y
  /// avisos) y envía una sola vez. La papeleta se arma al tocar (con el
  /// informe recién escrito: escribir no reconstruye la pantalla).
  Future<void> _confirmAndSend(
    Scoresheet Function() build,
    String homeName,
    String awayName,
  ) async {
    if (_sending || _confirming) return;
    _reportFocus.unfocus();
    final sheet = build();
    final warnings = LeagueScope.of(context).scoresheetGoalWarnings(sheet);
    _confirming = true;
    final bool? confirmed;
    try {
      confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => ConfirmSendDialog(
          summary: PapeletaPage.scoreSummary(
              homeName, sheet.homeGoals, sheet.awayGoals, awayName),
          warnings: warnings,
        ),
      );
    } finally {
      _confirming = false;
    }
    if (confirmed != true || !mounted || _sending) return;
    final repository = LeagueScope.repositoryOf(context);
    Future<void> submission;
    try {
      submission = repository.submitScoresheet(sheet);
    } catch (error) {
      submission = Future.error(error);
    }
    _track(submission);
  }

  void _edit(void Function(ScoresheetDraft draft) change) {
    final draft = _draft;
    if (draft == null || _sending) return;
    setState(() => change(draft));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final data = LeagueScope.of(context);
    final session = SessionScope.of(context).session;
    final access = ScoresheetAccess.of(session, data);
    final match = data.match(widget.matchId);
    void back() => Navigator.of(context).maybePop();

    if (match == null) {
      return _NoticeView(
        header: ScoresheetHeader(title: PapeletaPage.title, onBack: back),
        message: PapeletaPage.notFound,
      );
    }

    final home = data.club(match.homeId);
    final away = data.club(match.awayId);
    final homeName = home?.name ?? match.homeId;
    final awayName = away?.name ?? match.awayId;
    final draft = _draft;
    final editable = draft != null &&
        match.status == MatchStatus.pendingReport &&
        access.canFill(data, match);
    final sent = switch (match.status) {
      MatchStatus.pendingValidation || MatchStatus.finished =>
        data.scoresheet(match.id),
      _ => null,
    };

    ScoresheetHeader header({int? homeGoals, int? awayGoals}) =>
        ScoresheetHeader(
          title: PapeletaPage.headerTitle(match.round),
          onBack: back,
          home: home,
          away: away,
          homeName: homeName,
          awayName: awayName,
          homeGoals: homeGoals,
          awayGoals: awayGoals,
          date: PapeletaPage.dateLine(data, match),
        );

    if (!editable && sent == null) {
      return _NoticeView(
        header: header(),
        message: switch (match.status) {
          MatchStatus.suspended => PapeletaPage.suspendedNotice,
          MatchStatus.scheduled => PapeletaPage.scheduledNotice,
          // Pendiente para quien no puede llenarla (no se abre desde la
          // lista) o enviada sin papeleta que mostrar.
          _ => PapeletaPage.notSentNotice,
        },
      );
    }

    final round = data.round(match.round);
    final turno = data.club(round?.turnoClubId)?.name ?? PapeletaPage.noTurno;
    final referee = match.referee ?? PapeletaPage.noReferee;

    // Filas de cada equipo: al llenar, todo el plantel por número con lo
    // marcado en el borrador; en solo lectura, las líneas de la papeleta.
    // Un suspendido se puede marcar presente; su fila lleva la insignia
    // "Suspendido" para que el turno lo vea y la asociación lo revise al
    // validar.
    List<LineupEntry> entriesOf(String clubId, List<ScoresheetLine>? lines) {
      final suspended = data.suspendedForMatch(match.id, clubId);
      if (lines != null) {
        return [
          for (final l in lines)
            LineupEntry.fromLine(l, data.player(l.playerId),
                suspended: suspended.contains(l.playerId)),
        ];
      }
      return [
        for (final r in data.roster(clubId, match.serieId))
          LineupEntry.fromLine(
            draft!.line(r.player.id).toLine(r.player.id),
            r.player,
            suspended: suspended.contains(r.player.id),
          ),
      ];
    }

    final homeEntries = entriesOf(match.homeId, sent?.home);
    final awayEntries = entriesOf(match.awayId, sent?.away);
    final showingAway = editable ? draft.showingAway : _showingAway;
    final entries = showingAway ? awayEntries : homeEntries;
    final homeGoals = editable ? draft.homeGoals : sent!.homeGoals;
    final awayGoals = editable ? draft.awayGoals : sent!.awayGoals;
    final canChange = editable && !_sending;

    Scoresheet buildSheet() => draft!.toScoresheet(
          home: [for (final e in homeEntries) e.playerId],
          away: [for (final e in awayEntries) e.playerId],
        );
    final sheet = editable ? buildSheet() : null;
    final warnings =
        sheet == null ? const <String>[] : data.scoresheetGoalWarnings(sheet);

    Widget section(Widget child, {double top = AppSpacing.lg}) => Constrained(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
                AppSpacing.screen, top, AppSpacing.screen, 0),
            child: child,
          ),
        );

    final body = ListView(
      key: const PageStorageKey('papeleta'),
      padding: EdgeInsets.zero,
      children: [
        header(homeGoals: homeGoals, awayGoals: awayGoals),
        section(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(PapeletaPage.scoreTitle,
                  style: AppText.scoresheetEyebrow(context)),
              const SizedBox(height: AppSpacing.sm),
              Row(
                key: const ValueKey('papeleta-marcador'),
                children: [
                  Expanded(
                    child: ScoreStepper(
                      key: const ValueKey('papeleta-marcador-local'),
                      club: homeName,
                      value: homeGoals,
                      editable: editable,
                      onMinus: canChange && homeGoals > 0
                          ? () => _edit((d) => d.homeGoals--)
                          : null,
                      onPlus: canChange
                          ? () => _edit((d) => d.homeGoals++)
                          : null,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.gap),
                  Expanded(
                    child: ScoreStepper(
                      key: const ValueKey('papeleta-marcador-visita'),
                      club: awayName,
                      value: awayGoals,
                      editable: editable,
                      onMinus: canChange && awayGoals > 0
                          ? () => _edit((d) => d.awayGoals--)
                          : null,
                      onPlus: canChange
                          ? () => _edit((d) => d.awayGoals++)
                          : null,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        section(
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: InfoCard(
                    key: const ValueKey('papeleta-arbitro'),
                    title: PapeletaPage.refereeTitle,
                    value: referee,
                  ),
                ),
                const SizedBox(width: AppSpacing.gap),
                Expanded(
                  child: InfoCard(
                    key: const ValueKey('papeleta-turno'),
                    title: PapeletaPage.turnoTitle,
                    value: turno,
                  ),
                ),
              ],
            ),
          ),
        ),
        section(
          top: AppSpacing.scoresheetSectionTop,
          Lineup(
            key: const ValueKey('papeleta-alineacion'),
            homeName: homeName,
            awayName: awayName,
            showingAway: showingAway,
            onShowAway: (away) => editable
                ? setState(() => draft.showingAway = away)
                : setState(() => _showingAway = away),
            entries: entries,
            mode: !editable
                ? LineupMode.readOnly
                : _sending
                    ? LineupMode.locked
                    : LineupMode.edit,
            onTogglePresent: (id) => _edit((d) => d.line(id).togglePresent()),
            onGoal: (id) => _edit((d) => d.line(id).addGoal()),
            onYellow: (id) =>
                _edit((d) => d.line(id).yellow = !d.line(id).yellow),
            onRed: (id) => _edit((d) => d.line(id).red = !d.line(id).red),
          ),
        ),
        section(
          top: AppSpacing.scoresheetSectionTop,
          ReportField(
            key: const ValueKey('papeleta-informe'),
            controller: editable ? _report : null,
            focusNode: _reportFocus,
            enabled: canChange,
            readOnlyText: sent?.report ?? PapeletaPage.noReport,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
      ],
    );

    final Widget bottom;
    if (!editable) {
      final validated = match.status == MatchStatus.finished;
      bottom = SentBar(
        title: validated ? PapeletaPage.validatedTitle : PapeletaPage.sentTitle,
        body: validated ? PapeletaPage.validatedBody : PapeletaPage.sentBody,
        onBack: back,
        announce: _wasEditable,
      );
    } else {
      bottom = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (warnings.isNotEmpty) ...[
            InfoNotice(
              key: const ValueKey('papeleta-avisos'),
              text: warnings.join('\n'),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (draft.sendError ?? _error case final error?) ...[
            Semantics(
              container: true,
              liveRegion: true,
              child: Text(
                error,
                key: const ValueKey('papeleta-error'),
                style: AppText.inlineError(context),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          SendButton(
            sending: _sending,
            onPressed: () =>
                _confirmAndSend(buildSheet, homeName, awayName),
          ),
        ],
      );
    }

    return Scaffold(
      backgroundColor: c.background,
      body: Column(
        children: [
          Expanded(child: body),
          BottomBar(child: bottom),
        ],
      ),
    );
  }
}

/// Aviso corto en lugar del formulario: partido suspendido, aún no jugado,
/// pendiente para quien no puede llenarlo o que no existe.
class _NoticeView extends StatelessWidget {
  final Widget header;
  final String message;

  const _NoticeView({required this.header, required this.message});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.colors.background,
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            header,
            Constrained(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screen),
                child: EmptyNotice(
                  key: const ValueKey('papeleta-aviso'),
                  icon: Icons.info_outline_rounded,
                  title: message,
                  top: AppSpacing.xxl,
                ),
              ),
            ),
          ],
        ),
      );
}
