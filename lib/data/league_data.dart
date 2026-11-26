import 'models/club.dart';
import 'models/content.dart';
import 'models/league.dart';

export 'models/club.dart';
export 'models/content.dart';
export 'models/league.dart';

/// Fila de la tabla de posiciones de una serie.
class StandingRow {
  final Club club;
  final int position;
  final int played;
  final int won;
  final int drawn;
  final int lost;
  final int goalsFor;
  final int goalsAgainst;
  final int points;

  const StandingRow({
    required this.club,
    required this.position,
    required this.played,
    required this.won,
    required this.drawn,
    required this.lost,
    required this.goalsFor,
    required this.goalsAgainst,
    required this.points,
  });

  int get goalDifference => goalsFor - goalsAgainst;
}

/// Estadísticas de un jugador en la temporada.
class PlayerStats {
  final int matches;
  final int goals;
  final int yellows;
  final int reds;

  /// Asistencia en las fechas que jugó su equipo: (fecha, asistió).
  final List<(int, bool)> attendance;

  /// Cumple suspensión en el próximo partido de su equipo (ver
  /// [LeagueData.suspendedPlayerIds]).
  final bool suspended;

  const PlayerStats({
    required this.matches,
    required this.goals,
    required this.yellows,
    required this.reds,
    required this.attendance,
    required this.suspended,
  });
}

/// Resumen de un club en una serie para el detalle del equipo (mockup
/// "Club": Posición, Puntos y Del líder). Todo sale de la tabla CALCULADA
/// desde los resultados ([LeagueData.standings]).
class ClubSerieSummary {
  final Club club;
  final Serie serie;

  /// Fila del club en la tabla de la serie.
  final StandingRow standing;

  /// Puntos del primero de la tabla.
  final int leaderPoints;

  /// Equipos en la tabla de la serie.
  final int teams;

  const ClubSerieSummary({
    required this.club,
    required this.serie,
    required this.standing,
    required this.leaderPoints,
    required this.teams,
  });

  /// Resumen del club desde la tabla ya calculada de [serie] (la que entrega
  /// `LeagueRepository.standings`), o `null` si el club no está en ella.
  static ClubSerieSummary? fromTable(
    String clubId,
    Serie serie,
    List<StandingRow> table,
  ) {
    final row = table.where((r) => r.club.id == clubId).firstOrNull;
    if (row == null) return null;
    return ClubSerieSummary(
      club: row.club,
      serie: serie,
      standing: row,
      leaderPoints: table.first.points,
      teams: table.length,
    );
  }

  /// Posición (compartida con puntos iguales).
  int get position => standing.position;
  int get points => standing.points;

  /// Puntos que le faltan para alcanzar al líder (0 si es líder). El mockup
  /// lo muestra en negativo: "−13".
  int get pointsBehindLeader => leaderPoints - standing.points;

  bool get isLeader => pointsBehindLeader <= 0;

  /// false si aún no tiene resultados validados en la serie.
  bool get hasPlayed => standing.played > 0;
}

/// Jugador del plantel de un equipo, con su estado para la próxima fecha.
class RosterEntry {
  final Player player;

  /// Cumple suspensión en el próximo partido de su equipo (insignia
  /// "Suspendido" del mockup; ver [LeagueData.suspendedPlayerIds]).
  final bool suspended;

  const RosterEntry({required this.player, required this.suspended});
}

/// Todos los datos de la liga y las consultas que usan las pantallas. La
/// tabla y las estadísticas se CALCULAN desde los resultados validados, nunca
/// se escriben a mano; así funcionan igual con los datos oficiales.
class LeagueData {
  final int season;

  /// Última fecha validada (cuenta en la tabla).
  final int validatedRounds;

  /// Fecha que el turno está cargando.
  final int currentRound;

  final List<Serie> series;
  final List<Club> clubs;
  final List<Round> rounds;
  final List<Match> matches;
  final List<Player> players;
  /// Noticias, anuncios y eventos, de la más nueva a la más antigua (se
  /// ordenan al crear los datos; ver [newestFirst]).
  final List<NewsItem> news;
  final List<RuleDocument> documents;
  final List<UserAccount> users;

  /// Beneficios de la suscripción, en el orden del mockup Suscripción.
  final List<Benefit> benefits;

  final Map<String, Club> _clubs;
  final Map<String, Serie> _series;
  final Map<String, Player> _players;
  final Map<String, List<StandingRow>> _standingsCache = {};

  LeagueData({
    required this.season,
    required this.validatedRounds,
    required this.currentRound,
    required this.series,
    required this.clubs,
    required this.rounds,
    required this.matches,
    required this.players,
    required List<NewsItem> news,
    required this.documents,
    required this.users,
    this.benefits = const [],
  })  : _clubs = {for (final c in clubs) c.id: c},
        _series = {for (final s in series) s.id: s},
        _players = {for (final p in players) p.id: p},
        news = newestFirst(news);

  factory LeagueData.fromJson(Map<String, dynamic> json) {
    final meta = json['meta'] as Map<String, dynamic>;
    List<T> list<T>(String key, T Function(Map<String, dynamic>) f) => [
          for (final e in json[key] as List? ?? []) f(e as Map<String, dynamic>),
        ];

    return LeagueData(
      season: meta['temporada'] as int,
      validatedRounds: meta['fechasValidadas'] as int,
      currentRound: meta['fechaEnCarga'] as int,
      series: list('series', Serie.fromJson)
        ..sort((a, b) => a.order.compareTo(b.order)),
      clubs: list('clubes', Club.fromJson),
      rounds: list('fechas', Round.fromJson),
      matches: list('partidos', Match.fromJson),
      players: list('jugadores', Player.fromJson),
      news: list('noticias', NewsItem.fromJson),
      documents: list('documentos', RuleDocument.fromJson),
      users: list('usuarios', UserAccount.fromJson),
      benefits: list('beneficios', Benefit.fromJson),
    );
  }

  /// Beneficios que muestra el perfil de jugador ("Beneficios de tu
  /// suscripción"), en el mismo orden.
  List<Benefit> get profileBenefits =>
      [for (final b in benefits) if (b.inProfile) b];

  Club? club(String? id) => id == null ? null : _clubs[id];
  Serie? serie(String? id) => id == null ? null : _series[id];
  Player? player(String? id) => id == null ? null : _players[id];

  Round? round(int number) =>
      rounds.where((r) => r.number == number).firstOrNull;

  /// Próxima fecha a jugarse (la siguiente a la que está en carga).
  int get nextRound => currentRound + 1;

  List<Match> matchesOf({int? round, String? serieId, String? clubId}) => [
        for (final m in matches)
          if ((round == null || m.round == round) &&
              (serieId == null || m.serieId == serieId) &&
              (clubId == null || m.involves(clubId)))
            m,
      ];

  /// Noticias, anuncios y eventos de la directiva (DUMMY), de la más nueva a
  /// la más antigua; [type] deja solo las de ese tipo (chips de "Noticias y
  /// anuncios"). Las de la misma fecha van en el orden del archivo.
  /// [news] ya viene ordenada, así que solo se filtra.
  List<NewsItem> newsOf([NewsType? type]) => type == null
      ? List.unmodifiable(news)
      : [for (final n in news) if (n.type == type) n];

  /// Copia de [items] de la más nueva a la más antigua; con la misma fecha,
  /// en el orden en que llegaron. No cambia [items].
  static List<NewsItem> newestFirst(List<NewsItem> items) {
    final order = [for (var i = 0; i < items.length; i++) i]
      ..sort((a, b) {
        final byDate = items[b].date.compareTo(items[a].date);
        return byDate != 0 ? byDate : a.compareTo(b);
      });
    return [for (final i in order) items[i]];
  }

  /// Fixture de una serie en una fecha: primero el sábado y luego el
  /// domingo, cada día por hora (con la misma hora, en el orden del archivo).
  List<Match> fixture(int round, String serieId) {
    final list = matchesOf(round: round, serieId: serieId);
    final order = {for (var i = 0; i < list.length; i++) list[i]: i};
    return list
      ..sort((a, b) {
        if (a.saturday != b.saturday) return a.saturday ? -1 : 1;
        final byTime = minutesOf(a.time).compareTo(minutesOf(b.time));
        return byTime != 0 ? byTime : order[a]!.compareTo(order[b]!);
      });
  }

  /// Minutos desde la medianoche de una hora "H:MM" o "HH:MM"; una hora
  /// ilegible va al final del día.
  static int minutesOf(String time) {
    final parts = time.split(':');
    final h = parts.isNotEmpty ? int.tryParse(parts[0].trim()) : null;
    final m = parts.length > 1 ? int.tryParse(parts[1].trim()) : 0;
    if (h == null || m == null) return 24 * 60;
    return h * 60 + m;
  }

  /// Clubes con equipo en la serie.
  List<Club> clubsIn(String serieId) =>
      [for (final c in clubs) if (c.seriesIds.contains(serieId)) c];

  /// Series en que el club tiene equipo, en el orden de los chips (de la
  /// mayor a la menor). Los 7 clubes sin equipo en Honor no la incluyen.
  List<Serie> seriesOf(String clubId) {
    final ids = club(clubId)?.seriesIds ?? const [];
    return [for (final s in series) if (ids.contains(s.id)) s];
  }

  List<Player> squad(String clubId, String serieId) => [
        for (final p in players)
          if (p.clubId == clubId && p.serieId == serieId) p,
      ]..sort((a, b) => a.number.compareTo(b.number));

  /// Plantel de un club en una serie por número, cada jugador con su
  /// suspensión (calculada desde los partidos, ver [suspendedPlayerIds]).
  /// Vacío si el club no tiene equipo o plantel inscrito en la serie.
  List<RosterEntry> roster(String clubId, String serieId) {
    final suspended = suspendedPlayerIds(clubId, serieId);
    return [
      for (final p in squad(clubId, serieId))
        RosterEntry(player: p, suspended: suspended.contains(p.id)),
    ];
  }

  /// Jugadores del club en la serie que cumplen suspensión en su próximo
  /// partido: expulsados en el último partido VALIDADO de su equipo que aún
  /// no cumplen la fecha de castigo.
  ///
  /// La fecha se cumple con el siguiente partido que el equipo JUGÓ, aunque
  /// su papeleta no esté validada (por validar o pendiente de papeleta). No
  /// se cumple si el equipo descansó (turno) ni si su partido se suspendió.
  /// Una roja en un partido aún no validado no cuenta hasta validarse.
  /// Mismo criterio que el generador al armar las alineaciones.
  /// TODO(asociación): fechas de castigo por roja y por acumular amarillas
  /// (hoy, una fecha por roja).
  Set<String> suspendedPlayerIds(String clubId, String serieId) {
    Match? last;
    for (final m in matches) {
      if (m.serieId != serieId ||
          !m.involves(clubId) ||
          m.status != MatchStatus.finished) {
        continue;
      }
      if (last == null || m.round > last.round) last = m;
    }
    if (last == null) return const {};
    final lastRound = last.round;
    final served = matches.any((m) =>
        m.serieId == serieId &&
        m.involves(clubId) &&
        m.round > lastRound &&
        (m.status == MatchStatus.pendingValidation ||
            m.status == MatchStatus.pendingReport));
    if (served) return const {};
    final lineup = last.homeId == clubId ? last.homeLineup : last.awayLineup;
    return {
      for (final e in last.events)
        if (e.type == EventType.red && lineup.contains(e.playerId)) e.playerId,
    };
  }

  /// Si el jugador está suspendido para la próxima fecha.
  bool isSuspended(String playerId) {
    final p = _players[playerId];
    return p != null &&
        suspendedPlayerIds(p.clubId, p.serieId).contains(playerId);
  }

  /// Resumen del club en la serie (posición, puntos y distancia al líder),
  /// o `null` si el club no tiene equipo en ella.
  ClubSerieSummary? clubSummary(String clubId, String serieId) {
    final s = serie(serieId);
    if (s == null) return null;
    return ClubSerieSummary.fromTable(clubId, s, standings(serieId));
  }

  /// Tabla de una serie calculada con los partidos finalizados.
  /// TODO(asociación): criterio de desempate. Hoy, con puntos iguales, los
  /// clubes comparten posición y se ordenan por nombre (los que aún no han
  /// jugado, al final de su grupo).
  List<StandingRow> standings(String serieId) =>
      _standingsCache.putIfAbsent(serieId, () => _computeStandings(serieId));

  List<StandingRow> _computeStandings(String serieId) {
    final acc = {
      for (final c in clubsIn(serieId)) c.id: [0, 0, 0, 0, 0, 0],
    }; // pj, v, e, d, gf, gc

    for (final m in matches) {
      if (m.serieId != serieId || m.status != MatchStatus.finished) continue;
      final h = acc[m.homeId], a = acc[m.awayId];
      if (h == null || a == null || !m.hasScore) continue;
      final hg = m.homeGoals!, ag = m.awayGoals!;
      void add(List<int> t, int gf, int gc) {
        t[0]++;
        t[gf > gc ? 1 : gf == gc ? 2 : 3]++;
        t[4] += gf;
        t[5] += gc;
      }

      add(h, hg, ag);
      add(a, ag, hg);
    }

    final rows = [
      for (final e in acc.entries)
        (club: _clubs[e.key]!, v: e.value, pts: e.value[1] * 3 + e.value[2]),
    ]..sort((x, y) {
        final byPts = y.pts.compareTo(x.pts);
        if (byPts != 0) return byPts;
        // Con igual puntaje, los que no han jugado van después de los que
        // sí (la posición sigue compartida) y luego por nombre.
        final byPlayed = (x.v[0] == 0 ? 1 : 0).compareTo(y.v[0] == 0 ? 1 : 0);
        return byPlayed != 0 ? byPlayed : x.club.name.compareTo(y.club.name);
      });

    return [
      for (final r in rows)
        StandingRow(
          club: r.club,
          position: 1 + rows.where((o) => o.pts > r.pts).length,
          played: r.v[0],
          won: r.v[1],
          drawn: r.v[2],
          lost: r.v[3],
          goalsFor: r.v[4],
          goalsAgainst: r.v[5],
          points: r.pts,
        ),
    ];
  }

  StandingRow? standingOf(String serieId, String clubId) =>
      standings(serieId).where((r) => r.club.id == clubId).firstOrNull;

  /// Próximo partido del club en la serie (en la próxima fecha), o `null`
  /// si ese fin de semana descansa.
  Match? nextMatch(String clubId, String serieId) => matches
      .where((m) =>
          m.round == nextRound && m.serieId == serieId && m.involves(clubId))
      .firstOrNull;

  PlayerStats playerStats(String playerId) {
    final p = _players[playerId]!;
    final teamMatches = [
      for (final m in matches)
        if (m.serieId == p.serieId &&
            m.involves(p.clubId) &&
            m.status == MatchStatus.finished)
          m,
    ]..sort((a, b) => a.round.compareTo(b.round));

    var played = 0, goals = 0, yellows = 0, reds = 0;
    final attendance = <(int, bool)>[];
    for (final m in teamMatches) {
      final lineup = m.homeId == p.clubId ? m.homeLineup : m.awayLineup;
      final present = lineup.contains(playerId);
      attendance.add((m.round, present));
      if (present) played++;
      for (final e in m.events.where((e) => e.playerId == playerId)) {
        switch (e.type) {
          case EventType.goal:
            goals++;
          case EventType.yellow:
            yellows++;
          case EventType.red:
            reds++;
        }
      }
    }

    return PlayerStats(
      matches: played,
      goals: goals,
      yellows: yellows,
      reds: reds,
      attendance: attendance,
      suspended: isSuspended(playerId),
    );
  }
}
