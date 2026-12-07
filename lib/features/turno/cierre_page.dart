import 'package:flutter/material.dart';

import '../../core/session.dart';
import '../../core/theme.dart';
import '../../data/league_data.dart';
import '../../data/league_scope.dart';
import '../../data/match_sheet_store.dart';
import '../../data/models/match_sheet.dart';
import 'partido_page.dart';
import 'signature_view.dart';
import 'turno_route.dart';
import 'turno_steps.dart';

/// Etapa 6.6: paso 4 de 4 de la nueva papeleta (maqueta "Cierre y envío").
///
/// Arriba el resultado final con su resumen (goles, tarjetas, firmas) y
/// "Ver como papel"; el "Informe del partido"; las "Firmas de cierre"
/// (turno y árbitro) y, abajo, "Enviar papeleta", que pide confirmar
/// ("¿Enviar la papeleta a la asociación? Después ya no se puede
/// cambiar.", la única confirmación de la papeleta: es irreversible).
///
/// "‹ Partido" vuelve al partido para corregir ([MatchSheet.reopen]); el
/// resumen se actualiza al volver. Al enviar, la papeleta queda en solo
/// lectura ([MatchSheet.markSent]) y se manda a la asociación con el envío
/// de la etapa 4 (llega al Panel de la liga "por validar"). Si el envío no
/// sale (sin señal), queda guardada y se manda sola al volver a abrir
/// Partidos de la fecha ([sendQueuedSheets]).
class CierrePage extends StatefulWidget {
  final String matchId;

  const CierrePage({super.key, required this.matchId});

  static const String title = 'Cierre y envío';
  static const String backLabel = 'Partido';
  static const String resultLabel = 'RESULTADO FINAL';
  static const String paperLabel = 'Ver como papel';
  static const String reportLabel = 'Informe del partido';
  static const String reportHint =
      'Escribe o dicta con el micrófono del teclado';
  static const String closingTitle = 'Firmas de cierre';
  static const String signLabel = 'Firmar';
  static const String pendingSign = 'Falta firmar';
  static const String sendLabel = 'Enviar papeleta';
  static const String question =
      '¿Enviar la papeleta a la asociación? Después ya no se puede cambiar.';
  static const String reviewLabel = 'Revisar';
  static const String confirmLabel = 'Sí, enviar';
  static const String sendingTitle = 'Enviando…';
  static const String sentTitle = 'Papeleta enviada';
  static const String sentBody = 'La asociación la revisa para validarla.';
  static const String queuedTitle = 'Papeleta guardada';
  static const String queuedBody = 'Sin señal: se enviará sola cuando vuelva.';
  static const String doneLabel = 'Volver';
  static const String voidLabel = 'Anular firma';
  static const String keepLabel = 'Cerrar';

  static String eyebrow(String home, String away) =>
      'PASO 4 DE 4 · ${home.toUpperCase()} – ${away.toUpperCase()}';

  /// "Turno · El Tigre" / "Árbitro".
  static String signerName(ClosingSigner who, String? turno) => switch (who) {
    ClosingSigner.turno => turno == null ? 'Turno' : 'Turno · $turno',
    ClosingSigner.referee => 'Árbitro',
  };

  /// "Goles: N° 9 Fuentes (2) · N° 10 Mora" / "Goles: no hubo".
  static String goalsLine(List<String> scorers) =>
      'Goles: ${scorers.isEmpty ? 'no hubo' : scorers.join(' · ')}';

  /// "Tarjetas: 2 amarillas, sin rojas".
  static String cardsLine(int yellows, int reds) {
    String n(int v, String one, String many) =>
        v == 0 ? 'sin $many' : '$v ${v == 1 ? one : many}';
    if (yellows == 0 && reds == 0) return 'Tarjetas: no hubo';
    return 'Tarjetas: ${n(yellows, 'amarilla', 'amarillas')}, '
        '${n(reds, 'roja', 'rojas')}';
  }

  static String signedLine(int signed, int total) =>
      'Firmaron: $signed de $total jugadores';

  /// Aviso sobre "Enviar papeleta" con lo que falta firmar; deja enviar
  /// igual. `null` si no falta nada.
  /// TODO(asociación): qué firmas son obligatorias para enviar.
  static String? missingNotice(int players, List<ClosingSigner> closing) {
    final parts = [
      if (players == 1) '1 firma de jugador',
      if (players > 1) '$players firmas de jugadores',
      for (final who in closing)
        who == ClosingSigner.turno
            ? 'la firma del turno'
            : 'la firma del árbitro',
    ];
    if (parts.isEmpty) return null;
    final list = parts.length == 1
        ? parts.single
        : '${parts.sublist(0, parts.length - 1).join(', ')} y ${parts.last}';
    final verb = parts.length == 1 && players <= 1 ? 'Falta' : 'Faltan';
    return '$verb $list. Puedes enviar igual.';
  }

  @override
  State<CierrePage> createState() => _CierrePageState();
}

class _CierrePageState extends State<CierrePage> {
  final _report = TextEditingController();
  var _asking = false;
  String? _error;
  var _filled = false;

  MatchSheetStore? get _store => MatchSheetScope.maybeOf(context);

  MatchSheet _sheet() =>
      _store?.sheetOf(widget.matchId) ?? MatchSheet(matchId: widget.matchId);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_filled) return;
    _filled = true;
    _report.text = _sheet().report;
  }

  @override
  void dispose() {
    _report.dispose();
    super.dispose();
  }

  void _saveReport(String text) {
    final sheet = _sheet();
    if (!sheet.status.editable) return;
    _store?.save(sheet.withReport(text));
  }

  void _show(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  Future<void> _send() async {
    final store = _store;
    final sheet = _sheet().withReport(_report.text);
    if (sheet.status != SheetStatus.closed) return;
    final data = LeagueScope.of(context);
    final repository = LeagueScope.repositoryOf(context);
    final scoresheet = sheet.toScoresheet();
    try {
      data.checkScoresheet(scoresheet);
    } on ScoresheetRejected catch (e) {
      setState(() {
        _asking = false;
        _error = e.message;
      });
      return;
    }
    // Queda guardada y en solo lectura antes de mandarla: si el envío no
    // sale, se manda sola después (una sola vez, ver [sendQueuedSheets]).
    store?.save(sheet.markSent(at: DateTime.now()));
    setState(() {
      _asking = false;
      _error = null;
    });
    try {
      await repository.submitScoresheet(scoresheet);
    } catch (_) {
      // Sin señal (o ya se estaba enviando): queda en cola.
    }
    if (mounted) setState(() {});
  }

  Future<void> _showSigned(ClosingSigner who, String name, Signature s) async {
    final c = context.colors;
    final voidIt = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: c.surface,
      showDragHandle: true,
      isScrollControlled: true,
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
              Text(name, style: AppText.titularesName(context)),
              Text(_signedAt(s), style: AppText.firmasSigned(context)),
              const SizedBox(height: AppSpacing.md),
              AspectRatio(
                aspectRatio:
                    AppSizes.signatureThumbWidth /
                    AppSizes.signatureThumbHeight,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.signPaper,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: c.border,
                      width: AppSizes.lineupBorder,
                    ),
                  ),
                  child: CustomPaint(
                    painter: SignaturePainter(
                      strokes: s.strokes,
                      color: c.signInk,
                      strokeWidth: AppSizes.signStroke,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              OutlinedButton(
                key: const ValueKey('cierre-anular'),
                onPressed: () => Navigator.of(context).pop(true),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(AppSizes.signButton),
                  foregroundColor: c.danger,
                  side: BorderSide(
                    color: c.danger,
                    width: AppSizes.lineupBorder,
                  ),
                ),
                child: Text(
                  CierrePage.voidLabel,
                  style: AppText.titularesRole(context, color: c.danger),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextButton(
                key: const ValueKey('cierre-cerrar-firma'),
                onPressed: () => Navigator.of(context).pop(false),
                style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(AppSizes.signButton),
                ),
                child: Text(
                  CierrePage.keepLabel,
                  style: AppText.titularesRole(context, color: c.text),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (voidIt != true || !mounted) return;
    try {
      _store?.save(_sheet().clearClosing(who, at: DateTime.now()));
    } on ScoresheetRejected catch (e) {
      _show(e.message);
    }
  }

  void _onPop(bool didPop) {
    if (!didPop) {
      // Enviada: ya no se vuelve al partido; vuelve a la lista.
      closeSheetSteps(context);
      return;
    }
    final store = _store;
    final sheet = store?.sheetOf(widget.matchId);
    if (sheet != null && sheet.status == SheetStatus.closed) {
      store?.save(sheet.reopen(at: DateTime.now()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final data = LeagueScope.of(context);
    final repository = LeagueScope.repositoryOf(context);
    final sheet = _sheet();
    final match = data.match(widget.matchId);
    final homeId = match?.homeId ?? '';
    final awayId = match?.awayId ?? '';
    final homeName = data.club(homeId)?.name ?? homeId;
    final awayName = data.club(awayId)?.name ?? awayId;
    final turno = SessionScope.of(context).session?.account?.name;
    final editable = sheet.status == SheetStatus.closed;
    final sent =
        sheet.status == SheetStatus.sent ||
        sheet.status == SheetStatus.validated;
    final missingPlayers = sheet.lineup.length - sheet.signedCount;
    final missingClosing = [
      for (final who in ClosingSigner.values)
        if (!sheet.closingSignatures.containsKey(who)) who,
    ];

    return PopScope(
      canPop: !sent,
      onPopInvokedWithResult: (didPop, _) => _onPop(didPop),
      child: Scaffold(
        backgroundColor: c.background,
        body: Column(
          children: [
            StepHeader(
              backLabel: sent ? CierrePage.doneLabel : CierrePage.backLabel,
              eyebrow: CierrePage.eyebrow(homeName, awayName),
              title: CierrePage.title,
              step: 4,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: ListView(
                key: const ValueKey('cierre-lista'),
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
                        _Result(
                          sheet: sheet,
                          data: data,
                          homeName: homeName,
                          awayName: awayName,
                          onPaper: () => openPaper(context, widget.matchId),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          CierrePage.reportLabel,
                          style: AppText.cierreSection(context),
                        ),
                        const SizedBox(height: AppSpacing.tight),
                        TextField(
                          key: const ValueKey('cierre-informe'),
                          controller: _report,
                          enabled: editable,
                          minLines: 3,
                          maxLines: 6,
                          onChanged: _saveReport,
                          style: AppText.cierreReport(context),
                          decoration: InputDecoration(
                            hintText: CierrePage.reportHint,
                            filled: true,
                            fillColor: c.surface,
                            constraints: const BoxConstraints(
                              minHeight: AppSizes.reportField,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              borderSide: BorderSide(
                                color: c.borderStrong,
                                width: AppSizes.lineupBorder,
                              ),
                            ),
                            disabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              borderSide: BorderSide(
                                color: c.border,
                                width: AppSizes.lineupBorder,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              borderSide: BorderSide(
                                color: c.inverse,
                                width: AppSizes.lineupBorder,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Semantics(
                          header: true,
                          child: Text(
                            CierrePage.closingTitle,
                            style: AppText.cierreSection(context),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        for (final who in ClosingSigner.values) ...[
                          _ClosingRow(
                            key: ValueKey('cierre-firma-${who.code}'),
                            name: CierrePage.signerName(who, turno),
                            signature: sheet.closingSignatures[who],
                            onSign: editable
                                ? () => openClosingSign(
                                    context,
                                    widget.matchId,
                                    who,
                                    CierrePage.signerName(who, turno),
                                  )
                                : null,
                            onTap: editable
                                ? () => _showSigned(
                                    who,
                                    CierrePage.signerName(who, turno),
                                    sheet.closingSignatures[who]!,
                                  )
                                : null,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            ValueListenableBuilder<Set<String>>(
              valueListenable: repository.submittingScoresheets,
              builder: (context, sending, _) => _Footer(
                state: !sent
                    ? (_asking ? _FooterState.asking : _FooterState.idle)
                    : sending.contains(widget.matchId)
                    ? _FooterState.sending
                    : match?.status == MatchStatus.pendingReport
                    ? _FooterState.queued
                    : _FooterState.sent,
                notice: editable
                    ? (_error ??
                          CierrePage.missingNotice(
                            missingPlayers,
                            missingClosing,
                          ))
                    : null,
                error: _error != null,
                onAsk: () => setState(() {
                  FocusScope.of(context).unfocus();
                  _asking = true;
                  _error = null;
                }),
                onCancel: () => setState(() => _asking = false),
                onSend: _send,
                onDone: () => closeSheetSteps(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _signedAt(Signature s) {
  final h = s.signedAt.hour.toString().padLeft(2, '0');
  final m = s.signedAt.minute.toString().padLeft(2, '0');
  return 'Firmó $h:$m';
}

/// "RESULTADO FINAL", "Ver como papel", el marcador y el resumen.
class _Result extends StatelessWidget {
  final MatchSheet sheet;
  final LeagueData data;
  final String homeName;
  final String awayName;
  final VoidCallback onPaper;

  const _Result({
    required this.sheet,
    required this.data,
    required this.homeName,
    required this.awayName,
    required this.onPaper,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final score = sheet.score;
    final names = {for (final p in data.players) p.id: p.name};
    final summary = [
      CierrePage.goalsLine(scorersOf(sheet, data, names)),
      CierrePage.cardsLine(
        sheet.facts.where((f) => f.kind == FactKind.yellow).length,
        sheet.lineup.where((e) => sheet.sentOff(e.playerId)).length,
      ),
      CierrePage.signedLine(sheet.signedCount, sheet.lineup.length),
    ];
    return Container(
      key: const ValueKey('cierre-resultado'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: c.border, width: AppSizes.lineupBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  CierrePage.resultLabel,
                  style: AppText.cierreEyebrow(context),
                ),
              ),
              TextButton(
                key: const ValueKey('cierre-papel'),
                onPressed: onPaper,
                style: TextButton.styleFrom(
                  foregroundColor: c.text,
                  minimumSize: const Size(0, AppSizes.touchTarget),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                  ),
                ),
                child: Text(
                  CierrePage.paperLabel,
                  style: AppText.cierreLink(context),
                ),
              ),
            ],
          ),
          Semantics(
            label: '$homeName ${score.home}, $awayName ${score.away}',
            excludeSemantics: true,
            child: Row(
              key: const ValueKey('cierre-marcador'),
              children: [
                Expanded(
                  child: TeamName(homeName, style: AppText.cierreTeam(context)),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '${score.home} – ${score.away}',
                  style: AppText.cierreScore(context),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: TeamName(
                    awayName,
                    align: TextAlign.end,
                    style: AppText.cierreTeam(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            summary.join('\n'),
            key: const ValueKey('cierre-resumen'),
            style: AppText.cierreSummary(context),
          ),
        ],
      ),
    );
  }
}

/// Goleadores en orden de goles: "N° 9 Fuentes (2)"; al final, los goles
/// sin saber quién ("Sin saber quién (1)"). Los goles en contra no cuentan
/// como goles del jugador.
List<String> scorersOf(
  MatchSheet sheet,
  LeagueData data,
  Map<String, String> names,
) {
  final goals = <String, int>{};
  var unknown = 0;
  for (final f in sheet.facts) {
    if (f.kind == FactKind.goal && f.playerId != null) {
      goals[f.playerId!] = (goals[f.playerId!] ?? 0) + 1;
    } else if (f.kind == FactKind.unknownGoal) {
      unknown++;
    }
  }
  return [
    for (final e in goals.entries)
      () {
        final shirt = shirtOf(sheet.entryOf(e.key), data);
        final who = [
          if (shirt != null) 'N° $shirt',
          names[e.key] ?? e.key,
        ].join(' ');
        return e.value > 1 ? '$who (${e.value})' : who;
      }(),
    if (unknown > 0) 'Sin saber quién ($unknown)',
  ];
}

/// Una firma de cierre: pendiente (borde amarillo y "Firmar") o firmada
/// (hora y miniatura; tocar deja anularla).
class _ClosingRow extends StatelessWidget {
  final String name;
  final Signature? signature;
  final VoidCallback? onSign;
  final VoidCallback? onTap;

  const _ClosingRow({
    super.key,
    required this.name,
    required this.signature,
    required this.onSign,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final signature = this.signature;
    final radius = BorderRadius.circular(AppRadius.md);
    final status = signature == null
        ? CierrePage.pendingSign
        : _signedAt(signature);
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: AppText.firmasName(context)),
        const SizedBox(height: AppSpacing.hairline),
        Text(
          status,
          style: signature == null
              ? AppText.firmasPending(context)
              : AppText.firmasSigned(context),
        ),
      ],
    );
    if (signature != null) {
      return Semantics(
        button: onTap != null,
        label: '$name. $status',
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          color: c.surface,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: c.border, width: AppSizes.lineupBorder),
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(child: text),
                  const SizedBox(width: AppSpacing.sm),
                  SignatureThumb(signature: signature),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.gap,
      ),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: radius,
        border: Border.all(color: c.brand, width: AppSizes.lineupBorder),
      ),
      child: Row(
        children: [
          Expanded(child: text),
          if (onSign != null) ...[
            const SizedBox(width: AppSpacing.gap),
            Semantics(
              button: true,
              label: '${CierrePage.signLabel}: $name',
              excludeSemantics: true,
              onTap: onSign,
              child: FilledButton.icon(
                key: const ValueKey('cierre-firmar'),
                onPressed: onSign,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(
                    AppSizes.signButtonMinWidth,
                    AppSizes.signButton,
                  ),
                  backgroundColor: c.brand,
                  foregroundColor: c.onBrand,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  shape: RoundedRectangleBorder(borderRadius: radius),
                ),
                icon: const Icon(Icons.edit_outlined),
                label: Text(
                  CierrePage.signLabel,
                  style: AppText.firmasSign(context),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

enum _FooterState { idle, asking, sending, queued, sent }

/// Abajo: "Enviar papeleta", la confirmación, o cómo quedó el envío.
class _Footer extends StatelessWidget {
  final _FooterState state;
  final String? notice;
  final bool error;
  final VoidCallback onAsk;
  final VoidCallback onCancel;
  final VoidCallback onSend;
  final VoidCallback onDone;

  const _Footer({
    required this.state,
    required this.notice,
    required this.error,
    required this.onAsk,
    required this.onCancel,
    required this.onSend,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final notice = this.notice;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
    );

    final Widget child = switch (state) {
      _FooterState.idle => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (notice != null) ...[
            Semantics(
              liveRegion: true,
              child: Text(
                notice,
                key: const ValueKey('cierre-aviso'),
                style: error
                    ? AppText.titularesSuspended(context)
                    : AppText.stepFooterNotice(context),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          FilledButton.icon(
            key: const ValueKey('cierre-enviar'),
            onPressed: onAsk,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(AppSizes.sendButton),
              backgroundColor: c.brand,
              foregroundColor: c.onBrand,
              shape: shape,
            ),
            icon: const Icon(Icons.send_rounded),
            label: Text(
              CierrePage.sendLabel,
              style: AppText.titularesNext(context),
            ),
          ),
        ],
      ),
      _FooterState.asking => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              CierrePage.question,
              key: const ValueKey('cierre-pregunta'),
              style: AppText.cierreQuestion(context),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: const ValueKey('cierre-revisar'),
                  onPressed: onCancel,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(AppSizes.confirmButton),
                    foregroundColor: c.text,
                    side: BorderSide(
                      color: c.inverse,
                      width: AppSizes.lineupBorder,
                    ),
                    shape: shape,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      CierrePage.reviewLabel,
                      style: AppText.partidoUndo(context),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: FilledButton(
                  key: const ValueKey('cierre-si-enviar'),
                  onPressed: onSend,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(AppSizes.confirmButton),
                    backgroundColor: c.brand,
                    foregroundColor: c.onBrand,
                    shape: shape,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      CierrePage.confirmLabel,
                      style: AppText.titularesNext(context),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      _ => _SentBox(state: state, onDone: onDone),
    };

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.md,
        AppSpacing.screen,
        AppSpacing.lg + bottom,
      ),
      decoration: BoxDecoration(
        color: c.background,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: StepConstrained(child: child),
    );
  }
}

/// Recuadro negro tras enviar: "Papeleta enviada" / "Papeleta guardada"
/// (sin señal) / "Enviando…", con "Volver".
class _SentBox extends StatelessWidget {
  final _FooterState state;
  final VoidCallback onDone;

  const _SentBox({required this.state, required this.onDone});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (title, body) = switch (state) {
      _FooterState.sending => (CierrePage.sendingTitle, null),
      _FooterState.queued => (CierrePage.queuedTitle, CierrePage.queuedBody),
      _ => (CierrePage.sentTitle, CierrePage.sentBody),
    };
    return Container(
      key: const ValueKey('cierre-enviada'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: c.header,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          Icon(Icons.check_rounded, color: c.brand, size: AppSizes.toastIcon),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.cierreSentTitle(context)),
                  if (body != null)
                    Text(body, style: AppText.cierreSentBody(context)),
                ],
              ),
            ),
          ),
          TextButton(
            key: const ValueKey('cierre-volver'),
            onPressed: onDone,
            style: TextButton.styleFrom(
              foregroundColor: c.onHeader,
              minimumSize: const Size(0, AppSizes.touchTarget),
            ),
            child: Text(
              CierrePage.doneLabel,
              style: AppText.cierreLink(context, color: c.onHeader),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Ver como papel": la papeleta como hoja, con un formato provisional
/// propio. TODO(asociación): el formato oficial y el PDF llegan en la
/// etapa 7, con la papeleta en blanco de la asociación.
class PapelPage extends StatelessWidget {
  final String matchId;

  const PapelPage({super.key, required this.matchId});

  static const String title = 'Papeleta';
  static const String eyebrow = 'FORMATO PROVISIONAL';
  static const String backLabel = 'Cierre';
  static const String note =
      'Formato provisional: el oficial de la asociación llega después.';
  static const String reportTitle = 'Informe';
  static const String noReport = 'Sin informe.';

  /// "9 · Rodrigo Ortiz R. · T · 1 gol · amarilla".
  static String row({
    int? shirt,
    required String name,
    required LineupRole role,
    int goals = 0,
    int yellows = 0,
    bool sentOff = false,
  }) => [
    shirt == null ? '–' : '$shirt',
    name,
    role == LineupRole.starter ? 'T' : 'S',
    if (goals == 1) '1 gol',
    if (goals > 1) '$goals goles',
    if (yellows == 1 && !sentOff) 'amarilla',
    if (yellows >= 2) 'doble amarilla',
    if (sentOff && yellows < 2) 'roja',
  ].join(' · ');

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final data = LeagueScope.of(context);
    final sheet =
        MatchSheetScope.maybeOf(context)?.sheetOf(matchId) ??
        MatchSheet(matchId: matchId);
    final match = data.match(matchId);
    final names = {for (final p in data.players) p.id: p.name};
    final score = sheet.score;
    String club(String? id) => data.club(id)?.name ?? id ?? '';
    final turno = SessionScope.of(context).session?.account?.name;

    Widget team(Side side) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          club(side == Side.home ? match?.homeId : match?.awayId),
          style: AppText.papelTitle(context),
        ),
        const SizedBox(height: AppSpacing.xs),
        for (final e in sheet.lineupOf(side))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.hairline),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    row(
                      shirt: shirtOf(e, data),
                      name: names[e.playerId] ?? e.playerId,
                      role: e.role,
                      goals: sheet.goalsOf(e.playerId),
                      yellows: sheet.yellowsOf(e.playerId),
                      sentOff: sheet.sentOff(e.playerId),
                    ),
                    style: AppText.papelRow(context),
                  ),
                ),
                if (e.signature case final s?)
                  SignatureThumb(signature: s)
                else
                  const SizedBox(width: AppSizes.signatureThumbWidth),
              ],
            ),
          ),
      ],
    );

    return Scaffold(
      backgroundColor: c.background,
      body: Column(
        children: [
          StepHeader(
            backLabel: backLabel,
            eyebrow: eyebrow,
            title: title,
            step: 4,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: ListView(
              key: const ValueKey('papel-lista'),
              padding: const EdgeInsets.all(AppSpacing.screen),
              children: [
                StepConstrained(
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: c.signPaper,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      border: Border.all(color: c.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '${club(match?.homeId)} ${score.home} – '
                          '${score.away} ${club(match?.awayId)}',
                          style: AppText.papelTitle(context),
                        ),
                        if (match != null)
                          Text(
                            'Fecha ${match.round} · ${match.time}',
                            style: AppText.papelRow(context),
                          ),
                        const SizedBox(height: AppSpacing.md),
                        team(Side.home),
                        const SizedBox(height: AppSpacing.md),
                        team(Side.away),
                        const SizedBox(height: AppSpacing.md),
                        Text(reportTitle, style: AppText.papelTitle(context)),
                        Text(
                          sheet.report.trim().isEmpty ? noReport : sheet.report,
                          style: AppText.papelRow(context),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          CierrePage.closingTitle,
                          style: AppText.papelTitle(context),
                        ),
                        for (final who in ClosingSigner.values)
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  CierrePage.signerName(who, turno),
                                  style: AppText.papelRow(context),
                                ),
                              ),
                              if (sheet.closingSignatures[who] case final s?)
                                SignatureThumb(signature: s)
                              else
                                Text(
                                  CierrePage.pendingSign,
                                  style: AppText.papelRow(context),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                StepConstrained(
                  child: Text(note, style: AppText.papelNote(context)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
