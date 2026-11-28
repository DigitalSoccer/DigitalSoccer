import 'package:flutter/material.dart';

import '../../core/business_rules.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../data/league_data.dart';
import '../../data/league_scope.dart';
import '../../shared/club_shield.dart';
import '../../shared/date_format.dart';
import '../../shared/empty_notice.dart';
import '../../shared/fitted_name.dart';
import '../../shared/header_back_button.dart';
import '../../shared/info_notice.dart';
import '../../shared/striped_header.dart';
import '../inicio/inicio_page.dart';
import '../papeleta/papeleta_page.dart';
import '../turno/turno_route.dart';

/// Panel de la liga (mockup "Admin"): cabecera negra con franjas, "Volver",
/// "ADMINISTRACIÓN · SUPERVISIÓN DE LA ASOCIACIÓN", el título y tres cifras
/// (Clubes, Series y "Por validar" en amarillo); "Papeletas de la fecha n"
/// con "Revisar" y "Validar" por partido, y "Gestión" con sus seis
/// tarjetas.
///
/// Cambio pedido (información accionable): las cifras salen de los datos
/// (10 series, aunque el mockup dice 8); las papeletas son las de la fecha
/// en carga, con su serie en la línea de apoyo, y validar las cuenta en la
/// tabla y las estadísticas ([LeagueRepository.validateScoresheet], sin
/// confirmación: lo deshace "Reiniciar demostración"); y se agregan
/// "Inscripciones pendientes" y "Fechas sin turno", con el diseño de la
/// tarjeta-lista del mockup, solo si hay algo que mostrar.
///
/// Los datos ya están cargados ([LeagueScope]): no hay esqueleto ni error
/// de carga. Solo el administrador ve las acciones; otro perfil (no llega
/// desde Más) ve un aviso corto.
class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  /// Textos del mockup.
  static const String eyebrow = 'ADMINISTRACIÓN · SUPERVISIÓN DE LA ASOCIACIÓN';
  static const String title = 'Panel de la liga';
  static const String clubsLabel = 'Clubes';
  static const String seriesLabel = 'Series';
  static const String pendingLabel = 'Por validar';
  static String slipsTitle(int round) => 'Papeletas de la fecha $round';
  static const String review = 'Revisar';
  static const String validate = 'Validar';
  static const String validated = 'Validada';
  static const String managementTitle = 'Gestión';

  /// "Primera · Enviada por el turno · Dom 8 nov · 16:30": el mockup dice
  /// "Enviada por el turno · Sáb 24 oct · 14:00"; con 10 series se agrega
  /// la serie al comienzo.
  /// TODO(decisión): serie en la línea de apoyo.
  static String slipMeta(LeagueData data, Match match) => [
    if (data.serie(match.serieId) case final serie?) serie.name,
    'Enviada por el turno',
    PapeletaPage.dateLine(data, match),
  ].join(' · ');

  /// "Leinenweber – Jackson" y "0 – 3".
  static String slipMatch(String home, String away) => '$home – $away';
  static String slipScore(Match match) =>
      '${match.homeGoals ?? '–'} – ${match.awayGoals ?? '–'}';

  /// Mientras se valida (botón deshabilitado con indicador).
  /// TODO(decisión): el mockup cambia al instante; texto mínimo.
  static const String validating = 'Validando…';

  /// Una validación que falla sin mensaje propio del repositorio (los
  /// rechazos, [ScoresheetRejected], muestran el suyo).
  /// TODO(decisión): texto mínimo.
  static const String validateError =
      'No pudimos validar la papeleta. Inténtalo de nuevo.';

  /// Fecha en carga sin papeletas enviadas.
  /// TODO(decisión): el mockup no dibuja este caso; texto mínimo.
  static const String slipsEmptyTitle = 'Sin papeletas';
  static String slipsEmptyBody(int round) =>
      'No hay papeletas enviadas en la fecha $round.';

  /// Cambio pedido (no está en el mockup): clubes con la inscripción
  /// inicial pendiente. Solo informativo.
  /// TODO(decisión): textos.
  static const String inscriptionsTitle = 'Inscripciones pendientes';
  static String inscriptionPending() =>
      'Inscripción inicial ${formatClp(BusinessRules.clubInscription)} '
      'pendiente';

  /// Cambio pedido (no está en el mockup): fechas sin club en turno
  /// asignado, con su fin de semana ("Sáb 9 ene · Dom 10 ene"). Solo
  /// informativo.
  /// TODO(decisión): textos.
  static const String noTurnoTitle = 'Fechas sin turno';
  static String roundLabel(int number) => 'Fecha $number';
  static String weekend(Round round) =>
      '${shortDate(round.saturday)} · ${shortDate(round.sunday)}';

  /// Las seis tarjetas de "Gestión" del mockup (ícono, título, subtítulo).
  static List<(IconData, String, String)> get tiles => [
    (
      Icons.people_outline_rounded,
      'Usuarios y perfiles',
      'Administrador, turno y suscriptor',
    ),
    (
      Icons.shield_outlined,
      'Clubes e inscripciones',
      'Inscripción inicial ${formatClp(BusinessRules.clubInscription)}',
    ),
    (
      Icons.calendar_today_outlined,
      'Fixture y turnos',
      'Fechas, canchas y club en turno',
    ),
    (
      Icons.newspaper_outlined,
      'Noticias y anuncios',
      'Publicar afiches y avisos',
    ),
    (
      Icons.menu_book_outlined,
      'Reglamento',
      'Subir y actualizar documentos',
    ),
    (
      Icons.star_outline_rounded,
      'Suscripciones',
      'Jugadores suscritos y publicidad',
    ),
  ];

  /// Las tarjetas de "Gestión" aún no tienen pantalla: avisan con un
  /// mensaje corto.
  /// TODO(decisión): pantallas de gestión (no están en el mockup).
  static const String comingSoon = 'Próximamente';

  /// Si se llega sin ser administrador (desde Más no se puede).
  /// TODO(decisión): texto mínimo.
  static const String notAdmin =
      'Esta pantalla es solo para la administración de la liga.';

  /// Ancho máximo del contenido en pantallas anchas (igual que Inicio).
  static const double maxContentWidth = InicioPage.maxContentWidth;

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  /// Mensaje del último intento fallido de validar, por partido (se limpia
  /// al reintentar).
  final _errors = <String, String>{};

  Future<void> _validate(String matchId) async {
    setState(() => _errors.remove(matchId));
    try {
      await LeagueScope.repositoryOf(context).validateScoresheet(matchId);
    } on ScoresheetRejected catch (e) {
      if (mounted) setState(() => _errors[matchId] = e.message);
    } catch (_) {
      if (mounted) setState(() => _errors[matchId] = AdminPage.validateError);
    }
  }

  void _comingSoon() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text(AdminPage.comingSoon)));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final data = LeagueScope.of(context);
    final session = SessionScope.of(context).session;
    final isAdmin = session?.profile == Profile.admin;
    final round = data.currentRound;

    Widget section({
      required Key key,
      required double top,
      String? title,
      required Widget child,
    }) => _Constrained(
      child: Padding(
        key: key,
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screen,
          top,
          AppSpacing.screen,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null) ...[
              Semantics(
                header: true,
                child: Text(title, style: AppText.panelSection(context)),
              ),
              const SizedBox(height: AppSpacing.panelTitleBottom),
            ],
            child,
          ],
        ),
      ),
    );

    final header = _Header(
      stats: isAdmin
          ? _Stats(
              clubs: data.clubs.length,
              series: data.series.length,
              // Las de la fecha en carga: la cifra calza con la lista (lo
              // único que se puede validar desde aquí).
              pending: data
                  .scoresheetsForReview(round)
                  .where((m) => m.status == MatchStatus.pendingValidation)
                  .length,
            )
          : null,
      onBack: () => Navigator.of(context).maybePop(),
    );

    if (!isAdmin) {
      return Scaffold(
        backgroundColor: c.background,
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            header,
            section(
              key: const ValueKey('admin-sin-acceso'),
              top: AppSpacing.panelFirstSectionTop,
              child: const InfoNotice(text: AdminPage.notAdmin),
            ),
          ],
        ),
      );
    }

    final slips = data.scoresheetsForReview(round);
    final clubs = data.clubsWithPendingInscription;
    final rounds = data.roundsWithoutTurno;
    final repository = LeagueScope.repositoryOf(context);

    return Scaffold(
      backgroundColor: c.background,
      body: ListView(
        key: const PageStorageKey('admin'),
        padding: EdgeInsets.zero,
        children: [
          header,
          section(
            key: const ValueKey('admin-papeletas'),
            top: AppSpacing.panelFirstSectionTop,
            title: AdminPage.slipsTitle(round),
            child: slips.isEmpty
                ? EmptyNotice(
                    icon: Icons.fact_check_outlined,
                    title: AdminPage.slipsEmptyTitle,
                    body: AdminPage.slipsEmptyBody(round),
                    top: 0,
                  )
                : ValueListenableBuilder<Set<String>>(
                    valueListenable: repository.validatingScoresheets,
                    builder: (context, validating, _) => _ListCard(
                      children: [
                        for (final m in slips)
                          _SlipRow(
                            key: ValueKey('admin-papeleta-${m.id}'),
                            match: m,
                            home: data.club(m.homeId)?.name ?? m.homeId,
                            away: data.club(m.awayId)?.name ?? m.awayId,
                            meta: AdminPage.slipMeta(data, m),
                            validating: validating.contains(m.id),
                            // Ya validada: un rechazo de un toque doble
                            // ("ya se está validando") no se muestra.
                            error: m.status == MatchStatus.finished
                                ? null
                                : _errors[m.id],
                            onReview: () => openScoresheet(context, m.id),
                            onValidate: data.canValidate(m.id)
                                ? () => _validate(m.id)
                                : null,
                          ),
                      ],
                    ),
                  ),
          ),
          if (clubs.isNotEmpty)
            section(
              key: const ValueKey('admin-inscripciones'),
              top: AppSpacing.panelSectionTop,
              title: AdminPage.inscriptionsTitle,
              child: _ListCard(
                children: [
                  for (final club in clubs)
                    _InfoRow(
                      key: ValueKey('admin-inscripcion-${club.id}'),
                      leading: ClubShield(
                        club: club,
                        size: AppSizes.panelTileCircle,
                      ),
                      title: club.name,
                      body: AdminPage.inscriptionPending(),
                    ),
                ],
              ),
            ),
          if (rounds.isNotEmpty)
            section(
              key: const ValueKey('admin-sin-turno'),
              top: AppSpacing.panelSectionTop,
              title: AdminPage.noTurnoTitle,
              child: _ListCard(
                children: [
                  for (final r in rounds)
                    _InfoRow(
                      key: ValueKey('admin-fecha-${r.number}'),
                      title: AdminPage.roundLabel(r.number),
                      body: AdminPage.weekend(r),
                    ),
                ],
              ),
            ),
          section(
            key: const ValueKey('admin-gestion'),
            top: AppSpacing.panelSectionTop,
            title: AdminPage.managementTitle,
            child: _TileGrid(onTap: _comingSoon),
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
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AdminPage.maxContentWidth),
      child: child,
    ),
  );
}

// ---------------------------------------------------------------------------
// Cabecera negra (`padding: 12px 20px 22px 12px`).

class _Stats {
  final int clubs;
  final int series;
  final int pending;

  const _Stats({
    required this.clubs,
    required this.series,
    required this.pending,
  });
}

class _Header extends StatelessWidget {
  /// `null` sin las cifras (quien no es administrador).
  final _Stats? stats;
  final VoidCallback onBack;

  const _Header({required this.stats, required this.onBack});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    final stats = this.stats;
    return StripedHeader(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md + top,
        AppSpacing.xl,
        AppSpacing.panelHeaderBottom,
      ),
      child: _Constrained(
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
                      AdminPage.eyebrow,
                      style: AppText.eyebrow(context, color: c.brand),
                    ),
                    const SizedBox(height: AppSpacing.tight),
                    Semantics(
                      container: true,
                      header: true,
                      child: Text(
                        AdminPage.title,
                        style: AppText.title(context, color: c.onHeader),
                      ),
                    ),
                  ],
                ),
              ),
              if (stats != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    top: AppSpacing.panelStatsTop,
                    start: AppSpacing.sm,
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _StatBox(
                            key: const ValueKey('admin-clubes'),
                            value: stats.clubs,
                            label: AdminPage.clubsLabel,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.gap),
                        Expanded(
                          child: _StatBox(
                            key: const ValueKey('admin-series'),
                            value: stats.series,
                            label: AdminPage.seriesLabel,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.gap),
                        Expanded(
                          child: _StatBox(
                            key: const ValueKey('admin-por-validar'),
                            value: stats.pending,
                            label: AdminPage.pendingLabel,
                            highlighted: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Caja de una cifra (`padding: 10px 12px; border-radius: 14px`): con borde
/// gris sobre la cabecera o, [highlighted], amarilla ("Por validar").
class _StatBox extends StatelessWidget {
  final int value;
  final String label;
  final bool highlighted;

  const _StatBox({
    super.key,
    required this.value,
    required this.label,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      label: '$value $label',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.panelStatX,
          vertical: AppSpacing.panelStatY,
        ),
        decoration: BoxDecoration(
          color: highlighted ? c.brand : null,
          // El borde va por dentro (`box-sizing: border-box`), como el mockup.
          border: highlighted
              ? null
              : Border.all(color: c.headerLine, width: AppSizes.cardBorder),
          borderRadius: BorderRadius.circular(AppRadius.panelStat),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$value',
              maxLines: 1,
              style: AppText.panelStatValue(
                context,
                color: highlighted ? c.onBrand : c.onHeader,
              ),
            ),
            const SizedBox(height: AppSpacing.panelStatLabelTop),
            Text(
              label,
              style: highlighted
                  ? AppText.panelPendingLabel(context)
                  : AppText.panelStatLabel(context),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tarjeta-lista (`border-radius: 18px`) con una fila por elemento.

class _ListCard extends StatelessWidget {
  final List<Widget> children;

  const _ListCard({required this.children});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border, width: AppSizes.cardBorder),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: AppSizes.cardBorder, color: c.divider),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Título de una fila (14/800) que se achica si una palabra no cabe.
class _RowTitle extends StatelessWidget {
  final String text;

  const _RowTitle(this.text);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Text(
      text,
      style: AppText.panelRowTitle(
        context,
        size: fittedNameSize(
          text,
          AppText.panelRowTitle(context),
          MediaQuery.textScalerOf(context),
          constraints.maxWidth,
        ),
      ),
    ),
  );
}

/// Papeleta de un partido (`padding: 14px 16px`): "Local – Visita" y el
/// marcador, la línea de apoyo y los botones "Revisar" y "Validar".
class _SlipRow extends StatelessWidget {
  final Match match;
  final String home;
  final String away;
  final String meta;
  final bool validating;
  final String? error;
  final VoidCallback onReview;

  /// `null` si no se puede validar (ya validada).
  final VoidCallback? onValidate;

  const _SlipRow({
    super.key,
    required this.match,
    required this.home,
    required this.away,
    required this.meta,
    required this.validating,
    required this.error,
    required this.onReview,
    required this.onValidate,
  });

  @override
  Widget build(BuildContext context) {
    final title = AdminPage.slipMatch(home, away);
    final score = AdminPage.slipScore(match);
    final validated = match.status == MatchStatus.finished;
    final error = this.error;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.panelRowX,
        vertical: AppSpacing.panelRowY,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            label:
                '$home contra $away, ${match.homeGoals ?? '–'} a '
                '${match.awayGoals ?? '–'}. $meta',
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: _RowTitle(title)),
                    const SizedBox(width: AppSpacing.sm),
                    Text(score, style: AppText.panelScore(context)),
                  ],
                ),
                const SizedBox(height: AppSpacing.hairline),
                Text(meta, style: AppText.panelRowMeta(context)),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.panelButtonsTop),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _ReviewButton(
                    matchLabel: title,
                    onPressed: onReview,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: validated
                      ? const _ValidatedTag()
                      : _ValidateButton(
                          matchLabel: title,
                          validating: validating,
                          onPressed: onValidate,
                        ),
                ),
              ],
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Semantics(
              container: true,
              liveRegion: true,
              child: Text(
                error,
                key: ValueKey('admin-error-${match.id}'),
                style: AppText.inlineError(context),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Forma común de los botones "Revisar" y "Validar" (`min-height: 44px;
/// border-radius: 12px`; 13/800).
ButtonStyle _panelButtonStyle(BuildContext context) => ButtonStyle(
  minimumSize: const WidgetStatePropertyAll(Size(0, AppSizes.panelButton)),
  padding: const WidgetStatePropertyAll(
    EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
  ),
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  shape: WidgetStatePropertyAll(
    RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.panelButton),
    ),
  ),
  textStyle: WidgetStatePropertyAll(AppText.panelButton(context)),
);

/// "Revisar": contorno negro de 1,5 (abre la papeleta en solo lectura).
class _ReviewButton extends StatelessWidget {
  final String matchLabel;
  final VoidCallback onPressed;

  const _ReviewButton({required this.matchLabel, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      button: true,
      label: '${AdminPage.review}: $matchLabel',
      excludeSemantics: true,
      // La acción de toque va aquí: `excludeSemantics` descarta la del hijo.
      onTap: onPressed,
      child: OutlinedButton(
        onPressed: onPressed,
        style: _panelButtonStyle(context).merge(
          OutlinedButton.styleFrom(
            foregroundColor: c.text,
            side: BorderSide(color: c.text, width: AppSizes.panelButtonBorder),
          ),
        ),
        child: const Text(AdminPage.review, textAlign: TextAlign.center),
      ),
    );
  }
}

/// "Validar" (amarillo) o, mientras se valida, deshabilitado con un
/// indicador y "Validando…".
class _ValidateButton extends StatelessWidget {
  final String matchLabel;
  final bool validating;
  final VoidCallback? onPressed;

  const _ValidateButton({
    required this.matchLabel,
    required this.validating,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final onPressed = validating ? null : this.onPressed;
    return Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      liveRegion: validating,
      label: validating
          ? '${AdminPage.validating} $matchLabel'
          : '${AdminPage.validate}: $matchLabel',
      excludeSemantics: true,
      onTap: onPressed,
      child: FilledButton(
        key: const ValueKey('admin-validar'),
        onPressed: onPressed,
        style: _panelButtonStyle(context),
        child: validating
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox.square(
                    dimension: AppSizes.textButtonProgress,
                    child: CircularProgressIndicator(
                      strokeWidth: AppSizes.buttonProgressStroke,
                      // El color del texto del botón deshabilitado.
                      color: c.textMuted,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  const Flexible(
                    child: Text(
                      AdminPage.validating,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              )
            : const Text(AdminPage.validate, textAlign: TextAlign.center),
      ),
    );
  }
}

/// "Validada": negro con texto amarillo, como el mockup; ya no se toca (lo
/// deshace "Reiniciar demostración"). En oscuro lleva el borde de la
/// tarjeta negra.
class _ValidatedTag extends StatelessWidget {
  const _ValidatedTag();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      label: AdminPage.validated,
      excludeSemantics: true,
      child: Container(
        key: const ValueKey('admin-validada'),
        constraints: const BoxConstraints(minHeight: AppSizes.panelButton),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.blackCard,
          border: AppBorders.blackCard(context),
          borderRadius: BorderRadius.circular(AppRadius.panelButton),
        ),
        child: Text(
          AdminPage.validated,
          textAlign: TextAlign.center,
          style: AppText.panelButton(context, color: c.brand),
        ),
      ),
    );
  }
}

/// Fila informativa de la tarjeta-lista (`padding: 14px 16px`): [leading]
/// opcional (escudo), título y línea de apoyo.
class _InfoRow extends StatelessWidget {
  final Widget? leading;
  final String title;
  final String body;

  const _InfoRow({
    super.key,
    this.leading,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    final leading = this.leading;
    return Semantics(
      container: true,
      label: '$title. $body',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.panelRowX,
          vertical: AppSpacing.panelRowY,
        ),
        child: Row(
          children: [
            if (leading != null) ...[
              leading,
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _RowTitle(title),
                  const SizedBox(height: AppSpacing.hairline),
                  Text(body, style: AppText.panelRowMeta(context)),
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
// "Gestión": grilla de 2 columnas (`gap: 10px`).

class _TileGrid extends StatelessWidget {
  final VoidCallback onTap;

  const _TileGrid({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tiles = AdminPage.tiles;
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Ancho del texto de una tarjeta: la mitad, menos el relleno y el
        // borde. Se mide aquí (las filas usan `IntrinsicHeight`, que no
        // admite `LayoutBuilder` adentro).
        final textWidth =
            (constraints.maxWidth - AppSpacing.gap) / 2 -
            2 * (AppSpacing.panelTile + AppSizes.cardBorder);
        Widget tile(int i) {
          final (icon, title, sub) = tiles[i];
          return _Tile(
            key: ValueKey('admin-gestion-$i'),
            icon: icon,
            title: title,
            sub: sub,
            titleSize: fittedNameSize(
              title,
              AppText.panelTileTitle(context),
              scaler,
              textWidth,
            ),
            subSize: fittedNameSize(
              sub,
              AppText.panelTileSub(context),
              scaler,
              textWidth,
            ),
            onTap: onTap,
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < tiles.length; i += 2) ...[
              if (i > 0) const SizedBox(height: AppSpacing.gap),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: tile(i)),
                    const SizedBox(width: AppSpacing.gap),
                    Expanded(
                      child: i + 1 < tiles.length
                          ? tile(i + 1)
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Tarjeta de "Gestión" (`padding: 14px; min-height: 104px;
/// border-radius: 16px`): círculo amarillo suave con el ícono arriba y el
/// título y el subtítulo abajo.
class _Tile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String sub;
  final double titleSize;
  final double subSize;
  final VoidCallback onTap;

  const _Tile({
    super.key,
    required this.icon,
    required this.title,
    required this.sub,
    required this.titleSize,
    required this.subSize,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      button: true,
      label: '$title. $sub',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: c.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.panelTile),
          side: BorderSide(color: c.border, width: AppSizes.cardBorder),
        ),
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSizes.panelTileMinHeight,
            ),
            child: Padding(
              // El borde se dibuja por dentro: se suma para que el contenido
              // quede a 14 px de él (`box-sizing: border-box`).
              padding: const EdgeInsets.all(
                AppSpacing.panelTile + AppSizes.cardBorder,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: AppSizes.panelTileCircle,
                    height: AppSizes.panelTileCircle,
                    decoration: BoxDecoration(
                      color: c.brandSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icon,
                      size: AppSizes.panelTileIcon,
                      color: c.text,
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppText.panelTileTitle(context, size: titleSize),
                      ),
                      const SizedBox(height: AppSpacing.panelTileSubTop),
                      Text(
                        sub,
                        style: AppText.panelTileSub(context, size: subSize),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
