import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../data/league_data.dart';
import '../../data/league_scope.dart';
import '../../data/match_sheet_store.dart';
import '../../data/models/match_sheet.dart';
import 'signature_view.dart';

/// Etapa 6.4: pantalla para que el jugador firme (maqueta "Firmar", con el
/// teléfono de lado). Escribe su número de camiseta del día y firma con el
/// dedo o un lápiz táctil, "igual que en el papel". "Borrar" limpia el
/// recuadro; "Listo, firmé" guarda con [MatchSheet.sign], que no deja
/// firmar sin número, con un número repetido en el equipo ni sin trazo
/// ("Falta la firma.").
///
/// Pide al teléfono ponerse de lado mientras está abierta y lo devuelve
/// como estaba al salir. Si la pantalla queda vertical (tablet, navegador)
/// el recuadro va debajo de los datos. Si se cierra la app aquí, esa firma
/// se pierde (aún no se tocó "Listo"); las anteriores quedan guardadas.
///
/// Etapa 6.6: con [FirmarPage.closing] firma el cierre el turno o el
/// árbitro (sin número de camiseta), con [MatchSheet.signClosing].
class FirmarPage extends StatefulWidget {
  final String matchId;

  /// Jugador que firma; `null` en una firma de cierre.
  final String? playerId;

  /// Quién firma el cierre; `null` en la firma de un jugador.
  final ClosingSigner? closing;

  /// Nombre de quien firma el cierre ("Turno · El Tigre").
  final String? closingName;

  const FirmarPage({
    super.key,
    required this.matchId,
    required String this.playerId,
  }) : closing = null,
       closingName = null;

  const FirmarPage.closing({
    super.key,
    required this.matchId,
    required ClosingSigner this.closing,
    required String this.closingName,
  }) : playerId = null;

  static const String closingEyebrow = 'CIERRE DEL PARTIDO';

  static const String cancelLabel = 'Cancelar';
  static const String shirtLabel = 'Número de camiseta';
  static const String hint =
      'Firma con el dedo o con el lápiz, igual que en el papel.';
  static const String padHint = 'Firme aquí';
  static const String clearLabel = 'Borrar';
  static const String doneLabel = 'Listo, firmé';
  static const String missingShirt = 'Escribe el número de camiseta.';

  /// "A. PRAT · TITULAR".
  static String eyebrow(String club, LineupRole role) =>
      '${club.toUpperCase()} · ${role == LineupRole.starter ? 'TITULAR' : 'SUPLENTE'}';

  @override
  State<FirmarPage> createState() => _FirmarPageState();
}

class _FirmarPageState extends State<FirmarPage> {
  final _shirt = TextEditingController();
  List<List<int>> _strokes = const [];
  String? _error;
  var _filled = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_filled || widget.closing != null) return;
    _filled = true;
    // El número que trae (si anuló su firma) o el de su inscripción.
    final sheet = MatchSheetScope.maybeOf(context)?.sheetOf(widget.matchId);
    final shirt =
        sheet?.entryOf(widget.playerId!)?.shirt ??
        _player(LeagueScope.of(context))?.number;
    if (shirt != null) _shirt.text = '$shirt';
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(const []);
    _shirt.dispose();
    super.dispose();
  }

  Player? _player(LeagueData data) => widget.playerId == null
      ? null
      : data.players.where((p) => p.id == widget.playerId).firstOrNull;

  void _done() {
    final store = MatchSheetScope.maybeOf(context);
    final sheet =
        store?.sheetOf(widget.matchId) ?? MatchSheet(matchId: widget.matchId);
    final closing = widget.closing;
    if (closing != null) {
      try {
        store?.save(
          sheet.signClosing(closing, strokes: _strokes, at: DateTime.now()),
        );
        Navigator.of(context).pop(true);
      } on ScoresheetRejected catch (e) {
        setState(() => _error = e.message);
      }
      return;
    }
    final shirt = int.tryParse(_shirt.text.trim());
    if (shirt == null) {
      setState(() => _error = FirmarPage.missingShirt);
      return;
    }
    try {
      final next = sheet.sign(
        widget.playerId!,
        shirt: shirt,
        strokes: _strokes,
        at: DateTime.now(),
      );
      store?.save(next);
      Navigator.of(context).pop(true);
    } on ScoresheetRejected catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final data = LeagueScope.of(context);
    final store = MatchSheetScope.maybeOf(context);
    final playerId = widget.playerId;
    final closing = widget.closing != null;
    final entry = playerId == null
        ? null
        : store?.sheetOf(widget.matchId)?.entryOf(playerId);
    final player = _player(data);
    final match = data.match(widget.matchId);
    final clubId = entry?.side == Side.away ? match?.awayId : match?.homeId;
    final club = data.club(clubId)?.name ?? clubId ?? '';
    final padding = MediaQuery.paddingOf(context);
    final error = _error;

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        TextButton.icon(
          key: const ValueKey('firmar-cancelar'),
          onPressed: () => Navigator.of(context).maybePop(),
          style: TextButton.styleFrom(
            foregroundColor: c.onHeader,
            minimumSize: const Size(0, AppSizes.touchTarget),
            padding: EdgeInsets.zero,
          ),
          icon: const Icon(Icons.chevron_left_rounded),
          label: Text(
            FirmarPage.cancelLabel,
            style: AppText.titularesCount(context).copyWith(color: c.onHeader),
          ),
        ),
        Text(
          closing
              ? FirmarPage.closingEyebrow
              : FirmarPage.eyebrow(club, entry?.role ?? LineupRole.starter),
          style: AppText.titularesEyebrow(context),
        ),
        const SizedBox(height: AppSpacing.xs),
        Semantics(
          header: true,
          child: Text(
            widget.closingName ?? player?.name ?? playerId ?? '',
            style: AppText.firmarName(context),
          ),
        ),
        if (!closing) ...[
          const SizedBox(height: AppSpacing.md),
          Text(FirmarPage.shirtLabel, style: AppText.firmarLabel(context)),
          const SizedBox(height: AppSpacing.tight),
          SizedBox(
            width: AppSizes.shirtFieldWidth,
            height: AppSizes.shirtFieldHeight,
            child: TextField(
              key: const ValueKey('firmar-camiseta'),
              controller: _shirt,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(2),
              ],
              textAlign: TextAlign.center,
              textAlignVertical: TextAlignVertical.center,
              style: AppText.firmarShirt(context),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              decoration: InputDecoration(
                filled: true,
                fillColor: c.signPaper,
                contentPadding: EdgeInsets.zero,
                semanticCounterText: '',
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  borderSide: BorderSide(
                    color: c.brand,
                    width: AppSizes.shirtFieldBorder,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  borderSide: BorderSide(
                    color: c.brand,
                    width: AppSizes.shirtFieldBorder,
                  ),
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        Text(FirmarPage.hint, style: AppText.firmarHint(context)),
      ],
    );

    final pad = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: AppSizes.signPad,
          child: SignaturePad(
            key: const ValueKey('firmar-recuadro'),
            strokes: _strokes,
            hint: FirmarPage.padHint,
            onChanged: (s) => setState(() {
              _strokes = s;
              _error = null;
            }),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Semantics(
            liveRegion: true,
            child: Text(
              error,
              key: const ValueKey('firmar-error'),
              style: AppText.titularesSuspended(
                context,
              ).copyWith(color: c.brand),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: const ValueKey('firmar-borrar'),
                onPressed: () => setState(() => _strokes = const []),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(AppSizes.signPadButton),
                  side: BorderSide(
                    color: c.onHeader,
                    width: AppSizes.lineupBorder,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    FirmarPage.clearLabel,
                    style: AppText.firmarClear(context),
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                key: const ValueKey('firmar-listo'),
                onPressed: _done,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(AppSizes.signPadButton),
                  backgroundColor: c.brand,
                  foregroundColor: c.onBrand,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                ),
                icon: const Icon(Icons.check_rounded),
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    FirmarPage.doneLabel,
                    style: AppText.firmarDone(context),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );

    return Scaffold(
      backgroundColor: c.header,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide =
              constraints.maxWidth > AppSizes.signSidePanel * 2 + AppSpacing.xl;
          final content = wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: AppSizes.signSidePanel, child: info),
                    const SizedBox(width: AppSpacing.xl),
                    Expanded(child: pad),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    info,
                    const SizedBox(height: AppSpacing.lg),
                    pad,
                  ],
                );
          return SingleChildScrollView(
            key: const ValueKey('firmar-scroll'),
            // El recuadro no debe mover la pantalla al firmar.
            physics: const ClampingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppSpacing.xl + padding.left,
              AppSpacing.lg + padding.top,
              AppSpacing.xl + padding.right,
              AppSpacing.lg + padding.bottom,
            ),
            child: content,
          );
        },
      ),
    );
  }
}
