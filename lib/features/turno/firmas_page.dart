import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/league_data.dart';
import '../../data/league_scope.dart';
import '../../data/match_sheet_store.dart';
import '../../data/models/match_sheet.dart';
import '../../shared/segmented.dart';
import 'signature_view.dart';
import 'turno_route.dart';
import 'turno_steps.dart';

/// Etapa 6.4: paso 2 de 4 de la nueva papeleta, "Firmas" (maqueta "Nuevas
/// pantallas del turno"). El turno llama a cada jugador anotado en
/// Titulares y suplentes, toca "Firmar" y le pasa el teléfono
/// ([FirmarPage]). Arriba van los que faltan; abajo, los que firmaron, con
/// su número de camiseta, la hora y la firma.
///
/// Tocar a quien ya firmó muestra su firma en grande con "Anular firma"
/// (firmó otro en su nombre, firma mal hecha): queda en el historial y el
/// jugador vuelve a la lista de los que faltan.
class FirmasPage extends StatefulWidget {
  final String matchId;

  const FirmasPage({super.key, required this.matchId});

  static const String title = 'Firmas';
  static const String backLabel = 'Titulares';
  static const String intro =
      'Llama a cada jugador, toca Firmar y pásale el teléfono.';
  static const String signLabel = 'Firmar';
  static const String nextLabel = 'Siguiente: Partido';
  static const String voidLabel = 'Anular firma';
  static const String keepLabel = 'Cerrar';
  static const String emptyTeam =
      'Este equipo aún no tiene jugadores anotados. Vuelve a Titulares.';

  static String eyebrow(String home, String away) =>
      'PASO 2 DE 4 · ${home.toUpperCase()} – ${away.toUpperCase()}';

  /// Pestaña de un equipo: "A. Prat · 13 de 15".
  static String tab(String club, int signed, int total) =>
      '$club · $signed de $total';

  static String progress(int signed, int total) =>
      '$signed de $total jugadores firmaron';

  /// "Titular · falta firmar" / "Suplente · falta firmar".
  static String pending(LineupRole role) =>
      '${role == LineupRole.starter ? 'Titular' : 'Suplente'} · falta firmar';

  /// "Firmó 15:38" (o "Firmó atrasado 16:05").
  static String signedAt(Signature s) {
    final h = s.signedAt.hour.toString().padLeft(2, '0');
    final m = s.signedAt.minute.toString().padLeft(2, '0');
    return s.late ? 'Firmó atrasado $h:$m' : 'Firmó $h:$m';
  }

  /// Aviso sobre "Siguiente: Partido". `null` si firmaron todos.
  /// TODO(asociación): hasta cuándo firma un atrasado (por defecto, hasta
  /// el entretiempo) y si alguna firma es obligatoria.
  static String? footerNotice(int missing) {
    if (missing <= 0) return null;
    final what = missing == 1 ? 'Falta 1 firma' : 'Faltan $missing firmas';
    return '$what. Puedes seguir y hacer firmar a los atrasados hasta el '
        'entretiempo.';
  }

  @override
  State<FirmasPage> createState() => _FirmasPageState();
}

class _FirmasPageState extends State<FirmasPage> {
  Side _side = Side.home;

  MatchSheet _sheet(MatchSheetStore? store) =>
      store?.sheetOf(widget.matchId) ?? MatchSheet(matchId: widget.matchId);

  void _back() => Navigator.of(context).maybePop();

  /// "Siguiente: Partido". TODO(etapa 6.5): abrir "Partido"; mientras
  /// tanto vuelve a Partidos de la fecha, que muestra el paso en que va.
  void _next() => closeSheetSteps(context);

  Future<void> _showSigned(
    MatchSheetStore? store,
    LineupEntry entry,
    String name,
  ) async {
    final c = context.colors;
    final signature = entry.signature!;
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
              Text(
                entry.shirt == null ? name : '${entry.shirt}. $name',
                style: AppText.titularesName(context),
              ),
              Text(
                FirmasPage.signedAt(signature),
                style: AppText.firmasSigned(context),
              ),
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
                      strokes: signature.strokes,
                      color: c.signInk,
                      strokeWidth: AppSizes.signStroke,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              OutlinedButton(
                key: const ValueKey('firma-anular'),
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
                  FirmasPage.voidLabel,
                  style: AppText.titularesRole(context, color: c.danger),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextButton(
                key: const ValueKey('firma-cerrar'),
                onPressed: () => Navigator.of(context).pop(false),
                style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(AppSizes.signButton),
                ),
                child: Text(
                  FirmasPage.keepLabel,
                  style: AppText.titularesRole(context, color: c.text),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (voidIt != true || !mounted) return;
    final sheet = _sheet(store);
    try {
      store?.save(sheet.voidSignature(entry.playerId, at: DateTime.now()));
    } on ScoresheetRejected catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final data = LeagueScope.of(context);
    final store = MatchSheetScope.maybeOf(context);
    final sheet = _sheet(store);
    final match = data.match(widget.matchId);
    final homeId = match?.homeId ?? '';
    final awayId = match?.awayId ?? '';
    final homeName = data.club(homeId)?.name ?? homeId;
    final awayName = data.club(awayId)?.name ?? awayId;
    final names = {for (final p in data.players) p.id: p.name};

    int signedOf(Side side) =>
        sheet.lineupOf(side).where((e) => e.signed).length;
    final total = sheet.lineup.length;
    final signed = sheet.signedCount;

    final entries = sheet.lineupOf(_side);
    final pending = [
      for (final e in entries)
        if (!e.signed) e,
    ];
    // Los que firmaron, del último al primero: el que acaba de firmar queda
    // arriba, a la vista.
    final done = [
      for (final e in entries)
        if (e.signed) e,
    ]..sort((a, b) => b.signature!.signedAt.compareTo(a.signature!.signedAt));

    return Scaffold(
      backgroundColor: c.background,
      body: Column(
        children: [
          StepHeader(
            backLabel: FirmasPage.backLabel,
            eyebrow: FirmasPage.eyebrow(homeName, awayName),
            title: FirmasPage.title,
            step: 2,
            onBack: _back,
          ),
          Expanded(
            child: ListView(
              key: const ValueKey('firmas-lista'),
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
                      Text(
                        FirmasPage.intro,
                        style: AppText.titularesIntro(context),
                      ),
                      const SizedBox(height: AppSpacing.gap),
                      SegmentedChoice<Side>(
                        key: const ValueKey('firmas-equipos'),
                        options: [
                          (
                            Side.home,
                            FirmasPage.tab(
                              homeName,
                              signedOf(Side.home),
                              sheet.lineupOf(Side.home).length,
                            ),
                          ),
                          (
                            Side.away,
                            FirmasPage.tab(
                              awayName,
                              signedOf(Side.away),
                              sheet.lineupOf(Side.away).length,
                            ),
                          ),
                        ],
                        selected: _side,
                        trackRadius: AppRadius.scoresheetTabs,
                        optionRadius: AppRadius.scoresheetTab,
                        scaleDown: true,
                        onSelected: (side) => setState(() => _side = side),
                      ),
                      const SizedBox(height: AppSpacing.gap),
                      _Progress(signed: signed, total: total),
                      const SizedBox(height: AppSpacing.gap),
                      if (entries.isEmpty)
                        Text(
                          FirmasPage.emptyTeam,
                          style: AppText.titularesIntro(context),
                        ),
                      for (final e in pending) ...[
                        _PendingRow(
                          key: ValueKey('firma-${e.playerId}'),
                          name: names[e.playerId] ?? e.playerId,
                          role: e.role,
                          onSign: () =>
                              openSign(context, widget.matchId, e.playerId),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      for (final e in done) ...[
                        _SignedRow(
                          key: ValueKey('firma-${e.playerId}'),
                          entry: e,
                          name: names[e.playerId] ?? e.playerId,
                          onTap: () => _showSigned(
                            store,
                            e,
                            names[e.playerId] ?? e.playerId,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          StepFooter(
            label: FirmasPage.nextLabel,
            notice: FirmasPage.footerNotice(total - signed),
            onNext: _next,
          ),
        ],
      ),
    );
  }
}

/// "18 de 22 jugadores firmaron" con la barra verde.
class _Progress extends StatelessWidget {
  final int signed;
  final int total;

  const _Progress({required this.signed, required this.total});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppSizes.signaturesBar / 2);
    return Column(
      key: const ValueKey('firmas-avance'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          FirmasPage.progress(signed, total),
          style: AppText.firmasProgress(context),
        ),
        const SizedBox(height: AppSpacing.tight),
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: radius,
            child: Container(
              height: AppSizes.signaturesBar,
              color: c.surfaceMuted,
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(
                widthFactor: total == 0 ? 0 : signed / total,
                heightFactor: 1,
                child: ColoredBox(color: c.ok),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Jugador que falta firmar: borde amarillo y el botón "Firmar".
class _PendingRow extends StatelessWidget {
  final String name;
  final LineupRole role;
  final VoidCallback onSign;

  const _PendingRow({
    super.key,
    required this.name,
    required this.role,
    required this.onSign,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: AppText.titularesName(context)),
        const SizedBox(height: AppSpacing.hairline),
        Text(FirmasPage.pending(role), style: AppText.firmasPending(context)),
      ],
    );
    final button = FilledButton.icon(
      key: const ValueKey('firmar'),
      onPressed: onSign,
      style: FilledButton.styleFrom(
        minimumSize: const Size(
          AppSizes.signButtonMinWidth,
          AppSizes.signButton,
        ),
        backgroundColor: c.brand,
        foregroundColor: c.onBrand,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      icon: const Icon(Icons.edit_outlined),
      label: Text(FirmasPage.signLabel, style: AppText.firmasSign(context)),
    );
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.gap,
      ),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: c.brand, width: AppSizes.lineupBorder),
      ),
      child: Semantics(
        container: true,
        label: '$name. ${FirmasPage.pending(role)}',
        child: Row(
          children: [
            Expanded(child: ExcludeSemantics(child: text)),
            const SizedBox(width: AppSpacing.gap),
            Semantics(
              button: true,
              label: '${FirmasPage.signLabel}: $name',
              excludeSemantics: true,
              onTap: onSign,
              child: button,
            ),
          ],
        ),
      ),
    );
  }
}

/// Jugador que firmó: número de camiseta, nombre, "Firmó 15:38" y la
/// firma. Al tocarla se ve en grande con "Anular firma".
class _SignedRow extends StatelessWidget {
  final LineupEntry entry;
  final String name;
  final VoidCallback onTap;

  const _SignedRow({
    super.key,
    required this.entry,
    required this.name,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final signature = entry.signature!;
    final radius = BorderRadius.circular(AppRadius.md);
    return Semantics(
      button: true,
      label:
          '${entry.shirt ?? ''} $name. ${FirmasPage.signedAt(signature)}. '
          'Toca para ver la firma o anularla.',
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
                Container(
                  width: AppSizes.shirtBox,
                  height: AppSizes.shirtBox,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c.inverse,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${entry.shirt ?? ''}',
                      style: AppText.firmasShirt(context),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.gap),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: AppText.firmasName(context)),
                      const SizedBox(height: AppSpacing.hairline),
                      Text(
                        FirmasPage.signedAt(signature),
                        style: AppText.firmasSigned(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                SignatureThumb(signature: signature),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
