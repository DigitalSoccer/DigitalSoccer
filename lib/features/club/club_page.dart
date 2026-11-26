import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/session.dart';
import '../../core/theme.dart';
import '../../data/league_data.dart';
import '../../data/league_scope.dart';
import '../../shared/club_shield.dart';
import '../../shared/empty_notice.dart';
import '../../shared/fitted_name.dart';
import '../../shared/header_back_button.dart';
import '../../shared/pill_chips.dart';
import '../../shared/skeleton.dart';
import '../../shared/striped_header.dart';
import '../inicio/inicio_page.dart';
import '../jugador/jugador_route.dart';

/// Detalle del equipo (mockup "Club"): cabecera con escudo, nombre completo
/// y redes del club; chips con sus series; tres tarjetas con la estadística
/// básica (Posición, Puntos y Del líder) y el plantel de la serie con la
/// insignia "Suspendido".
///
/// Se abre desde Equipos y Clasificación (`openClubDetail`) dentro de la
/// pestaña Equipos: la barra inferior sigue a la vista y "Volver a equipos"
/// lleva a la grilla.
///
/// Las tarjetas salen de la tabla CALCULADA desde los resultados, pedida al
/// repositorio (`LeagueRepository.standings`, como Clasificación): mientras
/// llega se ve su esqueleto. El plantel y la suspensión salen de los datos
/// ya cargados (`LeagueData.roster`).
class ClubPage extends StatefulWidget {
  final Club club;

  const ClubPage({super.key, required this.club});

  /// Ancho máximo del contenido en pantallas anchas (igual que Inicio).
  static const double maxContentWidth = InicioPage.maxContentWidth;

  /// Línea bajo el nombre del club (texto del mockup).
  static const String subtitle = 'Club · ANFA Caupolicán';

  /// Pie del plantel (texto del mockup).
  static const String rosterFootnote =
      'Los nombres se cargan cuando el club inscribe su plantel.';

  /// Aviso si la red social no se pudo abrir.
  /// TODO(decisión): texto mínimo; el mockup no dibuja el error.
  static const String socialNotice = 'No pudimos abrir el enlace.';

  /// Abre el enlace de una red social fuera de la app (navegador o la app de
  /// la red). Devuelve `false` si no se pudo. Se reemplaza en las pruebas.
  /// Hoy las URL son de ejemplo (dummy, `example.com`): cuando existan las
  /// cuentas reales de los clubes, solo cambian los datos.
  static Future<bool> Function(Uri url) launchSocial = _launchExternal;

  static Future<bool> _launchExternal(Uri url) =>
      launchUrl(url, mode: LaunchMode.externalApplication);

  /// TODO(decisión): el mockup no dibuja un plantel vacío; texto mínimo (el
  /// pie del mockup ya explica cuándo se carga).
  static const String emptyRoster = 'Aún no hay jugadores inscritos';

  /// TODO(decisión): el mockup no dibuja un club sin equipos; texto mínimo.
  static const String noSeries = 'Este club aún no tiene series';

  /// TODO(decisión): el mockup no dibuja el error de carga; texto mínimo,
  /// con "Reintentar" como Clasificación.
  static const String loadError = 'No pudimos cargar la posición.';

  /// Serie con que abre el detalle: la del jugador de la cuenta si es de
  /// este club; si no, Primera; y si el club no tiene Primera, la primera de
  /// sus series. `null` si el club no tiene equipos.
  /// TODO(decisión): serie inicial del detalle del equipo.
  static Serie? initialSerie(Club club, LeagueData data, Session? session) {
    final series = data.seriesOf(club.id);
    if (series.isEmpty) return null;
    Serie? find(String? id) => series.where((s) => s.id == id).firstOrNull;
    final player = data.player(session?.account?.playerId);
    final own = player != null && player.clubId == club.id
        ? find(player.serieId)
        : null;
    return own ?? find('primera') ?? series.first;
  }

  /// "4°". Un club sin resultados en la serie muestra "–", como la tabla.
  /// TODO(decisión): el mockup no dibuja un club que aún no juega.
  static String positionText(ClubSerieSummary? s) =>
      s == null || !s.hasPlayed ? '–' : '${s.position}°';

  static String pointsText(ClubSerieSummary? s) =>
      s == null ? '–' : '${s.points}';

  /// "−13" (con el signo menos tipográfico del mockup).
  /// TODO(decisión): el mockup no dibuja al líder ni a un club que aún no
  /// juega. Texto mínimo: el líder muestra "0" (sin signo) y el que no ha
  /// jugado, "–".
  static String behindLeaderText(ClubSerieSummary? s) {
    if (s == null || !s.hasPlayed) return '–';
    final gap = s.pointsBehindLeader;
    return gap <= 0 ? '0' : '−$gap';
  }

  /// "11 jugadores" (singular con uno).
  static String playersCount(int count) =>
      count == 1 ? '1 jugador' : '$count jugadores';

  @override
  State<ClubPage> createState() => _ClubPageState();
}

enum _Status { loading, ready, error }

class _ClubPageState extends State<ClubPage> {
  bool _started = false;
  String? _serieId;
  _Status _status = _Status.loading;
  ClubSerieSummary? _summary;
  int _request = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final data = LeagueScope.of(context);
    final session = SessionScope.of(context).session;
    _serieId = ClubPage.initialSerie(widget.club, data, session)?.id;
    if (_serieId != null) _load();
  }

  /// Pide la tabla de la serie elegida para las tarjetas. Si llega al
  /// instante (datos en memoria) no pasa por el esqueleto. Una respuesta que
  /// llega después de cambiar de serie se descarta.
  void _load() {
    final id = ++_request;
    var sync = true;
    void apply(VoidCallback change) {
      if (!mounted || id != _request) return;
      sync ? change() : setState(change);
    }

    _status = _Status.loading;
    _summary = null;
    final serie = LeagueScope.of(context).serie(_serieId);
    try {
      if (serie == null) throw StateError('Serie desconocida: $_serieId');
      LeagueScope.repositoryOf(context)
          .standings(serie.id)
          .then(
            (rows) => apply(() {
              _summary = ClubSerieSummary.fromTable(
                widget.club.id,
                serie,
                rows,
              );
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

  Future<void> _openSocial(SocialLink link) async {
    final messenger = ScaffoldMessenger.of(context);
    final url = Uri.tryParse(link.url);
    var opened = false;
    if (url != null) {
      try {
        opened = await ClubPage.launchSocial(url);
      } catch (_) {
        opened = false;
      }
    }
    if (opened || !mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text(ClubPage.socialNotice)));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final data = LeagueScope.of(context);
    final club = widget.club;
    final series = data.seriesOf(club.id);
    final serie = data.serie(_serieId);

    final Widget stats = switch (_status) {
      _Status.loading => const _StatsSkeleton(),
      _Status.error => _StatsError(onRetry: _retry),
      _Status.ready => _Stats(summary: _summary),
    };

    return Scaffold(
      backgroundColor: c.background,
      body: ListView(
        key: PageStorageKey('club-${club.id}'),
        padding: EdgeInsets.zero,
        children: [
          _Header(
            club: club,
            onBack: () => Navigator.of(context).maybePop(),
            onSocial: _openSocial,
          ),
          if (serie == null)
            const _Constrained(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  0,
                  AppSpacing.screen,
                  AppSpacing.xxl,
                ),
                child: EmptyNotice(
                  icon: Icons.shield_outlined,
                  title: ClubPage.noSeries,
                ),
              ),
            )
          else ...[
            _SerieChips(
              series: series,
              selected: serie,
              onSelect: _selectSerie,
            ),
            _Constrained(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.card,
                  AppSpacing.screen,
                  0,
                ),
                child: stats,
              ),
            ),
            _Constrained(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.xl,
                  AppSpacing.screen,
                  0,
                ),
                child: _Roster(
                  serie: serie,
                  roster: data.roster(club.id, serie.id),
                  onOpen: (player) => openPlayerProfile(context, player.id),
                ),
              ),
            ),
            _Constrained(
              child: Padding(
                // `padding: 10px 4px 24px 4px` dentro de la sección (16).
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen + AppSpacing.xs,
                  AppSpacing.gap,
                  AppSpacing.screen + AppSpacing.xs,
                  AppSpacing.xxl,
                ),
                child: Text(
                  ClubPage.rosterFootnote,
                  style: AppText.body(context),
                ),
              ),
            ),
          ],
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
      constraints: const BoxConstraints(maxWidth: ClubPage.maxContentWidth),
      child: child,
    ),
  );
}

// ---------------------------------------------------------------------------
// Cabecera: volver, escudo, nombre completo, "Club · ANFA Caupolicán" y redes.

class _Header extends StatelessWidget {
  final Club club;
  final VoidCallback onBack;
  final ValueChanged<SocialLink> onSocial;

  const _Header({
    required this.club,
    required this.onBack,
    required this.onSocial,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    // TODO(decisión): definir si el detalle muestra redes sociales; hoy
    // opcionales por club, solo si existen (ninguna, una o las dos).
    final links = club.socialLinks;
    // Franja táctil transparente arriba y abajo de cada botón de red (de 36
    // a 44): se descuenta de las separaciones del mockup para que la
    // píldora quede donde la pone el mockup y la cabecera mida lo mismo.
    final slack = links.isEmpty ? 0.0 : _SocialButton.touchSlack;

    return StripedHeader(
      // `padding: 12px 20px 22px 12px` del mockup, más la barra de estado.
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md + top,
        AppSpacing.xl,
        AppSpacing.clubHeaderBottom - slack,
      ),
      child: _Constrained(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HeaderBackButton(label: 'Volver a equipos', onTap: onBack),
            Padding(
              padding: const EdgeInsets.only(left: AppSpacing.sm),
              child: Row(
                children: [
                  // El escudo sigue centrado con lo que se ve (sin la franja
                  // táctil de abajo).
                  Padding(
                    padding: EdgeInsets.only(bottom: slack),
                    child: ClubShield(
                      club: club,
                      size: AppSizes.clubShield,
                      ringColor: c.brand,
                      ringWidth: AppSizes.clubShieldRing,
                      initialsSize: AppText.clubInitialsSize,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        // Un nombre con una palabra que no cabe
                        // ("Ferrobadminton" a 320 px) se achica.
                        final style = DefaultTextStyle.of(
                          context,
                        ).style.merge(AppText.clubName(context));
                        final size = fittedNameSize(
                          club.fullName,
                          style,
                          MediaQuery.textScalerOf(context),
                          constraints.maxWidth,
                        );
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                club.fullName,
                                style: AppText.clubName(context, size: size),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              ClubPage.subtitle,
                              style: AppText.muted(
                                context,
                                color: c.onHeaderMuted,
                              ),
                            ),
                            if (links.isNotEmpty) ...[
                              SizedBox(height: AppSpacing.gap - slack),
                              Wrap(
                                spacing: AppSpacing.sm,
                                runSpacing: AppSpacing.sm - 2 * slack,
                                children: [
                                  for (final link in links)
                                    _SocialButton(
                                      key: ValueKey('red-${link.network.name}'),
                                      link: link,
                                      clubName: club.fullName,
                                      onTap: () => onSocial(link),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        );
                      },
                    ),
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

/// Botón de una red social: píldora con borde sobre la cabecera negra.
class _SocialButton extends StatelessWidget {
  /// Lo que el área táctil (44) sobresale de la píldora (36) arriba y abajo.
  static const double touchSlack =
      (AppSizes.touchTarget - AppSizes.socialButton) / 2;

  final SocialLink link;
  final String clubName;
  final VoidCallback onTap;

  const _SocialButton({
    super.key,
    required this.link,
    required this.clubName,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pill = Material(
      key: const ValueKey('red-pildora'),
      type: MaterialType.transparency,
      shape: StadiumBorder(side: BorderSide(color: c.onHeaderBorder)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSizes.socialButton),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.card),
            child: Center(
              widthFactor: 1,
              child: Text(
                link.label,
                maxLines: 1,
                style: AppText.socialButton(context),
              ),
            ),
          ),
        ),
      ),
    );

    // La píldora se dibuja de 36 como el mockup, pero se toca en 44×44: la
    // franja transparente de arriba y de abajo también responde. La cabecera
    // descuenta esa franja (ver [_Header]) para que nada se mueva.
    return Semantics(
      button: true,
      label: '${link.label} de $clubName',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: AppSizes.touchTarget,
            minHeight: AppSizes.touchTarget,
          ),
          child: Center(widthFactor: 1, heightFactor: 1, child: pill),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Chips de serie.

class _SerieChips extends StatelessWidget {
  final List<Serie> series;
  final Serie selected;
  final ValueChanged<String> onSelect;

  const _SerieChips({
    required this.series,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.card),
        child: _Constrained(
          child: PillChips(
            options: [for (final s in series) s.name],
            selected: selected.name,
            onSelected: (name) =>
                onSelect(series.firstWhere((s) => s.name == name).id),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              0,
              AppSpacing.screen,
              AppSpacing.md,
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tarjetas: Posición, Puntos y Del líder (amarilla).

class _Stats extends StatelessWidget {
  final ClubSerieSummary? summary;

  const _Stats({required this.summary});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return _StatsRow(
      cards: [
        _StatCard(
          key: const ValueKey('club-posicion'),
          value: ClubPage.positionText(summary),
          label: 'Posición',
        ),
        _StatCard(
          key: const ValueKey('club-puntos'),
          value: ClubPage.pointsText(summary),
          label: 'Puntos',
        ),
        _StatCard(
          key: const ValueKey('club-lider'),
          value: ClubPage.behindLeaderText(summary),
          label: 'Del líder',
          color: c.brandSoft,
          borderColor: c.brandSoftBorder,
          labelColor: c.textSoft,
        ),
      ],
    );
  }
}

/// Tres tarjetas del mismo ancho y alto (`flex: 1; gap: 10px`).
class _StatsRow extends StatelessWidget {
  final List<Widget> cards;

  const _StatsRow({required this.cards});

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.gap),
          Expanded(child: cards[i]),
        ],
      ],
    ),
  );
}

class _StatCard extends StatelessWidget {
  final String value;
  final String label;
  final Color? color;
  final Color? borderColor;
  final Color? labelColor;

  const _StatCard({
    super.key,
    required this.value,
    required this.label,
    this.color,
    this.borderColor,
    this.labelColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      label: '$label: $value',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: color ?? c.surface,
          border: Border.all(
            color: borderColor ?? c.border,
            width: AppSizes.cardBorder,
          ),
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: _StatContent(value: value, label: label, labelColor: labelColor),
      ),
    );
  }
}

/// Cifra y rótulo de una tarjeta. Con letra grande la cifra se achica para
/// caber en vez de partirse.
class _StatContent extends StatelessWidget {
  final String value;
  final String label;
  final Color? labelColor;

  const _StatContent({
    required this.value,
    required this.label,
    this.labelColor,
  });

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(value, maxLines: 1, style: AppText.statValue(context)),
      ),
      const SizedBox(height: AppSpacing.xs),
      Text(
        label,
        textAlign: TextAlign.center,
        style: AppText.statLabel(context, color: labelColor),
      ),
    ],
  );
}

/// Esqueleto de las tarjetas: los mismos bloques, del mismo alto.
class _StatsSkeleton extends StatelessWidget {
  const _StatsSkeleton();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget block(String label) => Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.md,
      ),
      // Con el mismo borde de 1 px que la tarjeta: nada salta al cargar.
      decoration: BoxDecoration(
        color: c.skeleton,
        border: Border.all(color: c.skeleton, width: AppSizes.cardBorder),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      // Contenido invisible: el bloque mide lo mismo que la tarjeta.
      child: Opacity(
        opacity: 0,
        child: _StatContent(value: '0', label: label),
      ),
    );

    return Skeleton(
      child: _StatsRow(
        cards: [block('Posición'), block('Puntos'), block('Del líder')],
      ),
    );
  }
}

class _StatsError extends StatelessWidget {
  final VoidCallback onRetry;

  const _StatsError({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.card),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border, width: AppSizes.cardBorder),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        children: [
          Text(
            ClubPage.loadError,
            textAlign: TextAlign.center,
            style: AppText.strong(context),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton(onPressed: onRetry, child: const Text('Reintentar')),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Plantel.

class _Roster extends StatelessWidget {
  final Serie serie;
  final List<RosterEntry> roster;
  final ValueChanged<Player> onOpen;

  const _Roster({
    required this.serie,
    required this.roster,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  'Plantel · ${serie.name}',
                  style: AppText.section(context),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              ClubPage.playersCount(roster.length),
              key: const ValueKey('club-plantel-total'),
              style: AppText.headerCount(context),
            ),
          ],
        ),
        if (roster.isEmpty)
          const EmptyNotice(
            key: ValueKey('club-plantel-vacio'),
            top: AppSpacing.gap,
            icon: Icons.groups_rounded,
            title: ClubPage.emptyRoster,
          )
        else ...[
          const SizedBox(height: AppSpacing.gap),
          Container(
            key: const ValueKey('club-plantel'),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: c.surface,
              border: Border.all(color: c.border, width: AppSizes.cardBorder),
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < roster.length; i++)
                  _PlayerRow(
                    key: ValueKey('jugador-${roster[i].player.id}'),
                    entry: roster[i],
                    divider: i < roster.length - 1,
                    onTap: () => onOpen(roster[i].player),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Fila de un jugador: número, nombre, insignia "Suspendido" si no juega la
/// próxima fecha y flecha al perfil.
class _PlayerRow extends StatelessWidget {
  /// Lo más que ocupa la insignia "Suspendido" del ancho de la fila; con la
  /// letra normal cabe entera (no es un estilo, es un tope).
  static const double _badgeMaxShare = 0.45;

  final RosterEntry entry;
  final bool divider;
  final VoidCallback onTap;

  const _PlayerRow({
    super.key,
    required this.entry,
    required this.divider,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final player = entry.player;
    const gap = SizedBox(width: AppSpacing.md);

    return Semantics(
      button: true,
      label: [
        'Número ${player.number}',
        player.name,
        if (entry.suspended) 'Suspendido',
      ].join('. '),
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: AppSizes.playerRow),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.card),
            decoration: BoxDecoration(
              border: divider
                  ? Border(bottom: BorderSide(color: c.divider))
                  : null,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) => Row(
                children: [
                  Container(
                    width: AppSizes.playerNumber,
                    height: AppSizes.playerNumber,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.background,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: c.border,
                        width: AppSizes.cardBorder,
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${player.number}',
                        maxLines: 1,
                        style: AppText.playerNumber(context),
                      ),
                    ),
                  ),
                  gap,
                  Expanded(
                    child: Padding(
                      // Un nombre en dos líneas no toca los bordes de la fila.
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xs,
                      ),
                      child: Text(player.name, style: AppText.strong(context)),
                    ),
                  ),
                  if (entry.suspended) ...[
                    gap,
                    // Con letra grande en pantallas angostas la insignia se
                    // achica para dejarle sitio al nombre (no se desborda).
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: constraints.maxWidth * _badgeMaxShare,
                      ),
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _SuspendedBadge(),
                      ),
                    ),
                  ],
                  gap,
                  Icon(
                    Icons.chevron_right_rounded,
                    size: AppSizes.rowChevron,
                    color: c.textMuted,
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

/// Píldora negra con "Suspendido" en amarillo.
class _SuspendedBadge extends StatelessWidget {
  const _SuspendedBadge();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.badgeX,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: c.blackCard,
        border: Border.all(
          color: c.blackCardBorder,
          width: AppSizes.cardBorder,
        ),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.block_rounded, size: AppSizes.badgeIcon, color: c.brand),
          const SizedBox(width: AppSpacing.badgeGap),
          Text('Suspendido', maxLines: 1, style: AppText.badge(context)),
        ],
      ),
    );
  }
}
