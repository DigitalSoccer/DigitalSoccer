import 'package:flutter/material.dart';

import '../../core/session.dart';
import '../../core/theme.dart';
import '../../data/league_data.dart';
import '../../data/league_scope.dart';
import '../../shared/club_shield.dart';
import '../../shared/coming_soon.dart';
import '../../shared/date_format.dart';
import '../../shared/liga_logo.dart';
import '../../shared/striped_header.dart';
import '../suscripcion/suscripcion_route.dart';
import 'overlap_layout.dart';

/// Pestaña Inicio (mockup "Inicio", aprobado sin cambios): tu equipo con su
/// posición y puntos, el próximo partido, un resumen de la clasificación,
/// noticias y la invitación a suscribirse.
///
/// Los datos llegan ya cargados por `LeagueLoader` (que muestra el esqueleto
/// y el error de carga), así que aquí solo hay estados vacíos.
class InicioPage extends StatelessWidget {
  /// "Ver fixture →": pestaña Partidos.
  final VoidCallback onOpenMatches;

  /// "Ver tabla completa": pestaña Tabla.
  final VoidCallback onOpenTable;

  const InicioPage({
    super.key,
    required this.onOpenMatches,
    required this.onOpenTable,
  });

  /// Ancho máximo del contenido en pantallas anchas.
  static const double maxContentWidth = 640;

  /// Serie que muestra Inicio: la del jugador de la cuenta; si no hay,
  /// Primera.
  /// TODO(decisión): serie de "tu equipo" para visitantes y cuentas sin
  /// jugador (hoy, Primera; podría elegirse).
  static Serie serieFor(Session session, LeagueData data) =>
      data.serie(data.player(session.account?.playerId)?.serieId) ??
      data.serie('primera') ??
      data.series.first;

  /// Club de "tu equipo": el administrador no tiene club propio.
  static Club? clubFor(Session session, LeagueData data) =>
      session.profile == Profile.admin ? null : data.club(session.clubId);

  /// La invitación a suscribirse es para quien puede hacerlo, igual que en
  /// Más: el visitante y el jugador (o "Ver la app como" Suscriptor) sin
  /// suscripción ([Session.hasSubscription]). El turno y el administrador
  /// no la ven.
  static bool invitesToSubscribe(Session session) =>
      switch (session.profile) {
        Profile.visitor => true,
        Profile.player || Profile.subscriber => !session.hasSubscription,
        Profile.turno || Profile.admin => false,
      };

  void _open(BuildContext context, String title) => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ComingSoon(title: title, stage: 3, pushed: true),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context).session!;
    final data = LeagueScope.of(context);
    final serie = serieFor(session, data);
    final club = clubFor(session, data);
    final standing = club == null ? null : data.standingOf(serie.id, club.id);

    final header = _Header(
      serie: serie,
      club: club,
      showChooseClub: session.isVisitor,
      standing: standing,
      leaderPoints: data.standings(serie.id).firstOrNull?.points,
      teams: data.standings(serie.id).length,
      onBell: () => _open(context, 'Noticias y anuncios'),
    );

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        if (club == null)
          header
        else
          OverlapLayout(
            overlap: 56,
            header: header,
            card: _Constrained(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _NextMatchCard(
                  club: club,
                  serie: serie,
                  onOpenMatches: onOpenMatches,
                ),
              ),
            ),
          ),
        _Constrained(
          child: _StandingsSection(
            serie: serie,
            clubId: club?.id,
            onOpenTable: onOpenTable,
          ),
        ),
        _Constrained(
          child: _NewsSection(
            news: data.news.take(3).toList(),
            onOpen: () => _open(context, 'Noticias y anuncios'),
          ),
        ),
        if (InicioPage.invitesToSubscribe(session))
          _Constrained(
            child: _SubscribeCard(onTap: () => openSubscription(context)),
          )
        else
          const SizedBox(height: 24),
      ],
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
          constraints:
              const BoxConstraints(maxWidth: InicioPage.maxContentWidth),
          child: child,
        ),
      );
}

/// Título de sección con su enlace subrayado a la derecha.
class _SectionTitle extends StatelessWidget {
  final String title;
  final String link;
  final VoidCallback onLink;

  const _SectionTitle({
    required this.title,
    required this.link,
    required this.onLink,
  });

  @override
  Widget build(BuildContext context) {
    return _LinkRow(
      leading: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(title, style: AppText.section(context)),
          ),
        ),
      ],
      link: _TextLink(label: link, underline: true, onTap: onLink),
    );
  }
}

/// Fila con un enlace a la derecha. Con letra grande el enlace ocupa como
/// mucho la mitad y pasa a dos líneas en vez de desbordar; con la letra
/// normal no cambia nada.
class _LinkRow extends StatelessWidget {
  final List<Widget> leading;
  final Widget link;

  const _LinkRow({required this.leading, required this.link});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        children: [
          ...leading,
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth / 2),
            child: link,
          ),
        ],
      ),
    );
  }
}

/// Enlace de texto 13/800 con área táctil de 44.
class _TextLink extends StatelessWidget {
  final String label;
  final bool underline;
  final VoidCallback onTap;

  const _TextLink({
    required this.label,
    required this.onTap,
    this.underline = false,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Align(
            widthFactor: 1,
            child: Text(
              label,
              style: AppText.link(context, underline: underline),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Cabecera: logo, campana y tu equipo.

class _Header extends StatelessWidget {
  final Serie serie;
  final Club? club;

  /// Aviso para elegir club (solo el visitante tiene "Mi club" en Más).
  final bool showChooseClub;
  final StandingRow? standing;
  final int? leaderPoints;
  final int teams;
  final VoidCallback onBell;

  const _Header({
    required this.serie,
    required this.club,
    required this.showChooseClub,
    required this.standing,
    required this.leaderPoints,
    required this.teams,
    required this.onBell,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    final club = this.club;

    return StripedHeader(
      // Con club, 84 abajo: la tarjeta del próximo partido sube 56 encima.
      padding: EdgeInsets.fromLTRB(20, 16 + top, 20, club == null ? 24 : 84),
      child: _Constrained(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // Con letra grande el logo se achica en vez de desbordar.
                const Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: LigaLogo(),
                    ),
                  ),
                ),
                _BellButton(onTap: onBell),
              ],
            ),
            // TODO(decisión): el mockup no dibuja Inicio sin club. Solo el
            // visitante ve el aviso (su Más tiene "Mi club"); el
            // administrador ve la cabecera sin "tu equipo".
            if (club == null) ...[
              if (showChooseClub) ...[
                const SizedBox(height: 22),
                Text(
                  'Elige tu club desde Más para ver su posición y su '
                  'próximo partido.',
                  style:
                      AppText.muted(context, size: 14, color: c.onHeaderMuted),
                ),
              ],
            ] else ...[
              const SizedBox(height: 22),
              Text(
                'TU EQUIPO · ${serie.name.toUpperCase()}',
                style: AppText.eyebrow(context, color: c.brand),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  // Anillo blanco por fuera (box-shadow del mockup).
                  ClubShield(club: club, size: 44, ringColor: c.onHeader),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      club.name,
                      style: AppText.heavy(context,
                          size: 22, height: 1.15, color: c.onHeader),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (standing != null)
                _Stats(
                  standing: standing!,
                  teams: teams,
                  leaderPoints: leaderPoints ?? standing!.points,
                )
              else
                // TODO(decisión): el mockup no dibuja un club sin equipo en
                // la serie.
                Text(
                  'Tu club no tiene equipo en ${serie.name}.',
                  style:
                      AppText.muted(context, size: 14, color: c.onHeaderMuted),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BellButton extends StatelessWidget {
  final VoidCallback onTap;

  const _BellButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: 'Noticias y anuncios',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        shape: CircleBorder(side: BorderSide(color: c.headerLine)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(
              Icons.notifications_none_rounded,
              size: 22,
              color: c.onHeader,
            ),
          ),
        ),
      ),
    );
  }
}

/// "4° de 17 · Posición" | "36 · Puntos · a 13 del líder".
class _Stats extends StatelessWidget {
  final StandingRow standing;
  final int teams;
  final int leaderPoints;

  const _Stats({
    required this.standing,
    required this.teams,
    required this.leaderPoints,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final big = AppText.number(context, size: 44, color: c.onHeader)
        .copyWith(height: 1);
    final label = AppText.muted(context, color: c.onHeaderMuted);
    final gap = leaderPoints - standing.points;
    // TODO(decisión): el mockup no dibuja al líder; con 0 de diferencia se
    // muestra "líder" en vez de "a 0 del líder".
    final pointsLabel = gap <= 0 ? 'Puntos · líder' : 'Puntos · a $gap del líder';

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 22,
      runSpacing: 12,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text.rich(
              TextSpan(
                text: '${standing.position}°',
                children: [
                  const WidgetSpan(child: SizedBox(width: 6)),
                  TextSpan(
                    text: 'de $teams',
                    style: AppText.muted(context,
                        size: 16, color: c.onHeaderMuted),
                  ),
                ],
              ),
              style: big,
            ),
            const SizedBox(height: 4),
            Text('Posición', style: label),
          ],
        ),
        Container(width: 1, height: 44, color: c.headerLine),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${standing.points}', style: big),
            const SizedBox(height: 4),
            Text(pointsLabel, style: label),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Tarjeta "Próximo partido".

/// Acceso para pruebas a la lógica de la tarjeta del próximo partido.
abstract final class InicioPageTestHooks {
  static String noMatchText(Round? round, int roundNumber, String clubId) =>
      _NextMatchCard.noMatchText(round, roundNumber, clubId);
}

class _NextMatchCard extends StatelessWidget {
  final Club club;
  final Serie serie;
  final VoidCallback onOpenMatches;

  const _NextMatchCard({
    required this.club,
    required this.serie,
    required this.onOpenMatches,
  });

  /// Texto de la tarjeta cuando el club no juega la próxima fecha.
  /// TODO(decisión): el mockup no dibuja estos casos; texto mínimo.
  static String noMatchText(Round? round, int roundNumber, String clubId) =>
      round == null
          ? 'No hay más fechas programadas.'
          : round.restingClubId == clubId
              ? 'Libre en la fecha $roundNumber'
              : 'Sin partido en la fecha $roundNumber';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final data = LeagueScope.of(context);
    final roundNumber = data.nextRound;
    final round = data.round(roundNumber);
    final match = data.nextMatch(club.id, serie.id);

    final Widget body;
    if (match != null && round != null) {
      body = _Fixture(
        match: match,
        home: data.club(match.homeId)!,
        away: data.club(match.awayId)!,
        date: match.saturday ? round.saturday : round.sunday,
      );
    } else {
      final text = noMatchText(round, roundNumber, club.id);
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            ClubShield(club: club, size: 52),
            const SizedBox(width: 12),
            Expanded(
              child: Text(text, style: AppText.strong(context, size: 16)),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: AppBorders.raised(context),
        boxShadow: AppShadows.raised(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('PRÓXIMO PARTIDO', style: AppText.eyebrow(context)),
              ),
              if (round != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: c.brandSoft,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Text(
                    'Fecha $roundNumber',
                    style: AppText.strong(context, size: 11),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          body,
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: c.border)),
            ),
            child: _LinkRow(
              leading: [
                if (match != null) ...[
                  Icon(Icons.place_outlined, size: 16, color: c.textMuted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(match.field, style: AppText.muted(context)),
                  ),
                ] else
                  const Spacer(),
              ],
              link: _TextLink(label: 'Ver fixture →', onTap: onOpenMatches),
            ),
          ),
        ],
      ),
    );
  }
}

class _Fixture extends StatelessWidget {
  final Match match;
  final Club home;
  final Club away;
  final DateTime date;

  const _Fixture({
    required this.match,
    required this.home,
    required this.away,
    required this.date,
  });

  @override
  Widget build(BuildContext context) {
    Widget team(Club club) => SizedBox(
          width: 92,
          child: Column(
            children: [
              ClubShield(club: club, size: 52),
              const SizedBox(height: 8),
              Text(
                club.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.strong(context, size: 12),
              ),
            ],
          ),
        );

    return Row(
      children: [
        team(home),
        Expanded(
          child: Padding(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                Text(
                  shortDate(date),
                  textAlign: TextAlign.center,
                  style: AppText.strong(context,
                      size: 12, color: context.colors.textMuted),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    match.time,
                    style: AppText.number(context, size: 30)
                        .copyWith(height: 1.1),
                  ),
                ),
              ],
            ),
          ),
        ),
        team(away),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Clasificación (resumen).

/// Filas del resumen: los 3 primeros y el propio club; si el club está entre
/// los 4 primeros (o no hay club), los 4 primeros.
List<StandingRow> inicioStandingRows(List<StandingRow> table, String? clubId) {
  final own = table.indexWhere((r) => r.club.id == clubId);
  if (own < 4) return table.take(4).toList();
  return [...table.take(3), table[own]];
}

class _StandingsSection extends StatelessWidget {
  final Serie serie;
  final String? clubId;
  final VoidCallback onOpenTable;

  const _StandingsSection({
    required this.serie,
    required this.clubId,
    required this.onOpenTable,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rows =
        inicioStandingRows(LeagueScope.of(context).standings(serie.id), clubId);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionTitle(
            title: 'Clasificación',
            link: 'Ver tabla completa',
            onLink: onOpenTable,
          ),
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: c.border),
            ),
            child: rows.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Aún no hay posiciones en ${serie.name}.',
                      style: AppText.muted(context, size: 14),
                    ),
                  )
                : Column(
                    children: [
                      for (var i = 0; i < rows.length; i++)
                        _StandingTile(
                          row: rows[i],
                          own: rows[i].club.id == clubId,
                          divider: i < rows.length - 1,
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _StandingTile extends StatelessWidget {
  final StandingRow row;
  final bool own;
  final bool divider;

  const _StandingTile({
    required this.row,
    required this.own,
    required this.divider,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      constraints: const BoxConstraints(minHeight: 50),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: own ? c.ownTeam : null,
        border: divider ? Border(bottom: BorderSide(color: c.divider)) : null,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: Text(
              '${row.position}',
              textAlign: TextAlign.center,
              style: AppText.number(context, size: 14),
            ),
          ),
          const SizedBox(width: 10),
          ClubShield(club: row.club, size: 28),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              row.club.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.strong(context),
            ),
          ),
          const SizedBox(width: 10),
          Text('${row.points}', style: AppText.number(context, size: 15)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Noticias y anuncios.

class _NewsSection extends StatelessWidget {
  final List<NewsItem> news;
  final VoidCallback onOpen;

  const _NewsSection({required this.news, required this.onOpen});

  /// Etiqueta de la tarjeta. El mockup usa una etiqueta libre por noticia
  /// ("SELECCIONES", "A BENEFICIO"…); los datos solo traen el tipo.
  /// TODO(decisión): agregar la etiqueta a las noticias si se quiere igual.
  static String tag(NewsType type) => switch (type) {
        NewsType.news => 'NOTICIA',
        NewsType.announcement => 'ANUNCIO',
        NewsType.event => 'EVENTO',
      };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, left: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: _SectionTitle(
              title: 'Noticias y anuncios',
              link: 'Ver todas',
              onLink: onOpen,
            ),
          ),
          if (news.isEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text(
                'No hay noticias por ahora.',
                style: AppText.muted(context, size: 14),
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(right: 16, bottom: 4),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < news.length; i++) ...[
                      if (i > 0) const SizedBox(width: 12),
                      _NewsCard(item: news[i], onTap: onOpen),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NewsCard extends StatelessWidget {
  final NewsItem item;
  final VoidCallback onTap;

  const _NewsCard({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (start, end, onTone) = AppNewsTones.of(item.tone);

    return SizedBox(
      width: 220,
      child: Material(
        color: c.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: c.border),
        ),
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 96,
                alignment: Alignment.bottomLeft,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [start, end],
                  ),
                ),
                child: Text(
                  _NewsSection.tag(item.type),
                  style: AppText.heavy(context,
                      size: 11, letterSpacing: 0.88, color: onTone),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Text(
                  item.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.strong(context).copyWith(height: 1.3),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// "Hazte suscriptor".

class _SubscribeCard extends StatelessWidget {
  final VoidCallback onTap;

  const _SubscribeCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      child: Semantics(
        button: true,
        label: 'Hazte suscriptor. Tu perfil con foto y estadísticas, y '
            'acceso a premios.',
        excludeSemantics: true,
        child: Material(
          color: c.brand,
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.card),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: c.onBrand,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.star_outline_rounded,
                        size: 24, color: c.brand),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hazte suscriptor',
                          style: AppText.heavy(context, color: c.onBrand),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Tu perfil con foto y estadísticas, y acceso a '
                          'premios.',
                          style: AppText.muted(context, color: c.onBrand),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Icon(Icons.chevron_right_rounded, size: 20, color: c.onBrand),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
