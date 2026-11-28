import 'models/club.dart';
import 'models/content.dart';
import 'models/league.dart';
import 'models/scoresheet.dart';

export 'models/club.dart';
export 'models/content.dart';
export 'models/league.dart';
export 'models/scoresheet.dart';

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
  final Map<String, Match> _matches;

  /// Papeletas enviadas desde este teléfono (envío SIMULADO de los datos de
  /// muestra), por partido. Sus partidos ya vienen aplicados en [matches]
  /// (ver [withScoresheet]).
  final Map<String, Scoresheet> _sentScoresheets;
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
    Map<String, Scoresheet> sentScoresheets = const {},
  })  : _clubs = {for (final c in clubs) c.id: c},
        _matches = {for (final m in matches) m.id: m},
        _sentScoresheets = Map.unmodifiable(sentScoresheets),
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
  Set<String> suspendedPlayerIds(String clubId, String serieId) =>
      _suspendedBefore(clubId, serieId);

  /// Jugadores de [clubId] que cumplen su suspensión EN el partido
  /// [matchId] (p. ej. la papeleta de la fecha en carga, que ya se jugó):
  /// expulsados en el último partido validado de su equipo en la serie
  /// ANTERIOR a ese partido, sin otro partido jugado entre medio. Misma
  /// regla que [suspendedPlayerIds], vista desde ese partido: para uno de
  /// la próxima fecha da lo mismo. Vacío si el partido no existe o el club
  /// no lo juega.
  Set<String> suspendedForMatch(String matchId, String clubId) {
    final m = match(matchId);
    if (m == null || !m.involves(clubId)) return const {};
    return _suspendedBefore(clubId, m.serieId, beforeRound: m.round);
  }

  /// La regla de [suspendedPlayerIds], contando solo los partidos de fechas
  /// anteriores a [beforeRound] (todos, si es `null`).
  Set<String> _suspendedBefore(String clubId, String serieId,
      {int? beforeRound}) {
    bool counts(Match m) =>
        m.serieId == serieId &&
        m.involves(clubId) &&
        (beforeRound == null || m.round < beforeRound);
    Match? last;
    for (final m in matches) {
      if (!counts(m) || m.status != MatchStatus.finished) continue;
      if (last == null || m.round > last.round) last = m;
    }
    if (last == null) return const {};
    final lastRound = last.round;
    final served = matches.any((m) =>
        counts(m) &&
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

  // -------------------------------------------------------------------------
  // Turno y papeleta (etapa 4).
  // -------------------------------------------------------------------------

  /// Partido por su id, o `null` si no existe.
  Match? match(String? id) => id == null ? null : _matches[id];

  /// Si [clubId] puede llenar las papeletas de la fecha [round]: es el club
  /// en turno de esa fecha y la fecha es la que está en carga. No considera
  /// el perfil ni el modo demostración ("Ver la app como"), que resuelve la
  /// sesión.
  /// TODO(asociación): acceso del turno (hoy, el club que descansa).
  bool canFillScoresheets(String? clubId, int round) =>
      clubId != null &&
      round == currentRound &&
      this.round(round)?.turnoClubId == clubId;

  /// Si el partido admite una papeleta nueva: es de la fecha en carga y
  /// espera su papeleta ([MatchStatus.pendingReport]). Un suspendido, uno ya
  /// enviado (por validar o validado) o de otra fecha, no.
  bool canSubmitScoresheet(String matchId) => _matchProblem(matchId) == null;

  /// Revisa una papeleta antes de enviarla; lanza [ScoresheetRejected] con
  /// un mensaje que se puede mostrar si no se puede enviar:
  ///
  /// - el partido no existe, no es de la fecha en carga, está suspendido, ya
  ///   tiene papeleta o aún no espera la suya;
  /// - el marcador o los goles de un jugador son negativos;
  /// - un jugador no es del plantel de su lado (club y serie del partido) o
  ///   aparece dos veces;
  /// - un ausente tiene goles o tarjetas.
  ///
  /// Que los goles de los jugadores no sumen el marcador NO bloquea el envío
  /// (decisión aprobada: solo se avisa, ver [scoresheetGoalWarnings]); lo
  /// revisa la asociación al validar. Un jugador suspendido se puede marcar
  /// presente por la misma razón.
  void checkScoresheet(Scoresheet sheet) {
    final problem = _matchProblem(sheet.matchId);
    if (problem != null) throw ScoresheetRejected(problem);
    final m = _matches[sheet.matchId]!;
    if (sheet.homeGoals < 0 || sheet.awayGoals < 0) {
      throw const ScoresheetRejected('El marcador no puede ser negativo.');
    }
    final seen = <String>{};
    for (final (clubId, lines) in [
      (m.homeId, sheet.home),
      (m.awayId, sheet.away),
    ]) {
      final clubName = club(clubId)?.name ?? clubId;
      for (final line in lines) {
        final p = _players[line.playerId];
        if (p == null || p.clubId != clubId || p.serieId != m.serieId) {
          throw ScoresheetRejected('Un jugador de la papeleta no es del '
              'plantel de $clubName en ${serie(m.serieId)?.name ?? m.serieId}.');
        }
        if (!seen.add(line.playerId)) {
          throw ScoresheetRejected(
              '${p.name} aparece dos veces en la papeleta.');
        }
        if (line.goals < 0) {
          throw ScoresheetRejected(
              'Los goles de ${p.name} no pueden ser negativos.');
        }
        if (!line.present && line.hasEvents) {
          throw ScoresheetRejected(
              '${p.name} no asistió: no puede tener goles ni tarjetas.');
        }
      }
    }
  }

  /// Avisos (no bloquean el envío) cuando los goles anotados a los jugadores
  /// de un equipo no suman su marcador, p. ej. "Los goles de A. Prat suman
  /// 1; el marcador dice 2." Vacía si todo cuadra o el partido no existe.
  List<String> scoresheetGoalWarnings(Scoresheet sheet) {
    final m = _matches[sheet.matchId];
    if (m == null) return const [];
    return [
      for (final (clubId, lines, score) in [
        (m.homeId, sheet.home, sheet.homeGoals),
        (m.awayId, sheet.away, sheet.awayGoals),
      ])
        if (lines.fold<int>(0, (sum, l) => sum + l.goals) case final goals
            when goals != score)
          'Los goles de ${club(clubId)?.name ?? clubId} suman $goals; '
              'el marcador dice $score.',
    ];
  }

  /// Por qué el partido no admite una papeleta nueva, o `null` si la admite.
  String? _matchProblem(String matchId) {
    final m = _matches[matchId];
    if (m == null) return 'No encontramos este partido.';
    if (m.round != currentRound) {
      return 'Solo se cargan papeletas de la fecha en carga '
          '(fecha $currentRound).';
    }
    return switch (m.status) {
      MatchStatus.pendingReport => null,
      MatchStatus.suspended => 'El partido está suspendido: no lleva papeleta.',
      MatchStatus.pendingValidation ||
      MatchStatus.finished =>
        'La papeleta de este partido ya se envió.',
      MatchStatus.scheduled => 'Este partido aún no se juega.',
    };
  }

  /// Los datos con la papeleta aplicada: el partido pasa a "por validar"
  /// con el marcador, las alineaciones (los presentes, por número), el
  /// árbitro que ya tenía y los goles y tarjetas de cada jugador, sin minuto.
  /// No cambia estos datos. Revisa la papeleta antes ([checkScoresheet]).
  ///
  /// La tabla, las estadísticas y las suspensiones no cambian: solo cuentan
  /// partidos validados, y para la suspensión un partido por validar ya
  /// contaba como jugado (igual que uno pendiente de papeleta).
  LeagueData withScoresheet(Scoresheet sheet) {
    checkScoresheet(sheet);
    final m = _matches[sheet.matchId]!;
    return _withMatch(
      _applyScoresheet(m, sheet),
      sentScoresheets: {..._sentScoresheets, sheet.matchId: sheet},
    );
  }

  /// Copia de estos datos con [match] en lugar del partido de su id (y, si
  /// se dan, otras papeletas enviadas). La tabla se vuelve a calcular.
  LeagueData _withMatch(Match match,
          {Map<String, Scoresheet>? sentScoresheets}) =>
      LeagueData(
        season: season,
        validatedRounds: validatedRounds,
        currentRound: currentRound,
        series: series,
        clubs: clubs,
        rounds: rounds,
        matches: [for (final x in matches) x.id == match.id ? match : x],
        players: players,
        news: news,
        documents: documents,
        users: users,
        benefits: benefits,
        sentScoresheets: sentScoresheets ?? _sentScoresheets,
      );

  Match _applyScoresheet(Match m, Scoresheet sheet) {
    List<String> byNumber(List<String> ids) => [...ids]..sort(
        (a, b) => (_players[a]?.number ?? 0).compareTo(_players[b]?.number ?? 0));
    final lines = sheet.lines;
    return Match(
      id: m.id,
      round: m.round,
      serieId: m.serieId,
      homeId: m.homeId,
      awayId: m.awayId,
      saturday: m.saturday,
      time: m.time,
      field: m.field,
      status: MatchStatus.pendingValidation,
      homeGoals: sheet.homeGoals,
      awayGoals: sheet.awayGoals,
      referee: m.referee,
      homeLineup: byNumber(sheet.homePresent),
      awayLineup: byNumber(sheet.awayPresent),
      // Sin minuto: primero los goles, luego las amarillas y las rojas;
      // cada grupo, local y visita en el orden de la papeleta.
      events: [
        for (final l in lines)
          for (var i = 0; i < l.goals; i++)
            MatchEvent(type: EventType.goal, playerId: l.playerId),
        for (final l in lines)
          if (l.yellow) MatchEvent(type: EventType.yellow, playerId: l.playerId),
        for (final l in lines)
          if (l.red) MatchEvent(type: EventType.red, playerId: l.playerId),
      ],
    );
  }

  /// Papeleta de un partido que ya la tiene, para verla en solo lectura:
  ///
  /// - enviada desde este teléfono: la guardada, tal cual (con el informe y
  ///   la hora de envío);
  /// - "por validar" o validada en los datos: armada desde el partido (los
  ///   presentes de la alineación y los goles y tarjetas de sus eventos),
  ///   con todo el plantel de cada club por número (los demás, ausentes),
  ///   sin informe ni hora de envío.
  ///
  /// `null` si el partido no existe o aún no tiene papeleta.
  Scoresheet? scoresheet(String matchId) {
    final sent = _sentScoresheets[matchId];
    if (sent != null) return sent;
    final m = _matches[matchId];
    if (m == null ||
        !m.hasScore ||
        (m.status != MatchStatus.pendingValidation &&
            m.status != MatchStatus.finished)) {
      return null;
    }
    List<ScoresheetLine> side(String clubId, List<String> lineup) {
      final ids = [
        for (final p in squad(clubId, m.serieId)) p.id,
        for (final id in lineup)
          if (_players[id]?.clubId != clubId || _players[id]?.serieId != m.serieId)
            id,
      ];
      return [
        for (final id in ids)
          ScoresheetLine(
            playerId: id,
            present: lineup.contains(id),
            goals: m.events
                .where((e) => e.playerId == id && e.type == EventType.goal)
                .length,
            yellow: m.events
                .any((e) => e.playerId == id && e.type == EventType.yellow),
            red: m.events.any((e) => e.playerId == id && e.type == EventType.red),
          ),
      ];
    }

    return Scoresheet(
      matchId: m.id,
      homeGoals: m.homeGoals!,
      awayGoals: m.awayGoals!,
      home: side(m.homeId, m.homeLineup),
      away: side(m.awayId, m.awayLineup),
    );
  }

  /// Avance de carga de una serie en una fecha ("Avance de carga N de M"):
  /// papeletas enviadas (por validar o validadas) de los partidos que se
  /// pueden llenar (los suspendidos no cuentan).
  ScoresheetProgress scoresheetProgress(int round, String serieId) {
    var sent = 0, total = 0;
    for (final m in matchesOf(round: round, serieId: serieId)) {
      if (m.status == MatchStatus.suspended) continue;
      total++;
      if (m.status == MatchStatus.pendingValidation ||
          m.status == MatchStatus.finished) {
        sent++;
      }
    }
    return ScoresheetProgress(sent: sent, total: total);
  }

  // -------------------------------------------------------------------------
  // Panel de la liga del administrador (etapa 5).
  // -------------------------------------------------------------------------

  /// Si la asociación puede validar la papeleta del partido: existe y está
  /// "por validar" ([MatchStatus.pendingValidation]), venga del archivo
  /// (p. ej. p1441 en los datos de muestra) o enviada desde el teléfono.
  bool canValidate(String matchId) => _validationProblem(matchId) == null;

  /// Revisa antes de validar; lanza [ScoresheetRejected] con un mensaje que
  /// se puede mostrar si el partido no existe o no está por validar (ya
  /// validado, sin papeleta, suspendido o sin jugarse).
  void checkValidation(String matchId) {
    final problem = _validationProblem(matchId);
    if (problem != null) throw ScoresheetRejected(problem);
  }

  /// Por qué no se puede validar la papeleta del partido, o `null` si se
  /// puede.
  String? _validationProblem(String matchId) {
    final m = _matches[matchId];
    if (m == null) return 'No encontramos este partido.';
    return switch (m.status) {
      MatchStatus.pendingValidation =>
        m.hasScore ? null : 'La papeleta de este partido no tiene marcador.',
      MatchStatus.finished => 'La papeleta de este partido ya está validada.',
      MatchStatus.pendingReport =>
        'Este partido aún no tiene papeleta para validar.',
      MatchStatus.suspended => 'El partido está suspendido: no lleva papeleta.',
      MatchStatus.scheduled => 'Este partido aún no se juega.',
    };
  }

  /// Los datos con la papeleta de [matchId] validada: el partido pasa de
  /// "por validar" a finalizado ([MatchStatus.finished]) con el mismo
  /// marcador, alineaciones y eventos. No cambia estos datos. Revisa antes
  /// ([checkValidation]).
  ///
  /// Desde ahí cuenta en todo lo que se CALCULA desde los partidos
  /// finalizados: la tabla ([standings], [clubSummary]), las estadísticas y
  /// la asistencia ([playerStats]) y las suspensiones
  /// ([suspendedPlayerIds]: una roja validada suspende para la próxima
  /// fecha). Si la papeleta se envió desde este teléfono, [scoresheet] la
  /// sigue entregando tal cual (con el informe y la hora de envío).
  LeagueData withValidation(String matchId) {
    checkValidation(matchId);
    return _withMatch(_matches[matchId]!.withStatus(MatchStatus.finished));
  }

  /// Papeletas de la fecha [round] para revisar en el panel ("Papeletas de
  /// la fecha N"): los partidos con papeleta, por validar ("Validar") o ya
  /// validados ("Validada"), de todas las series. Al validar una, sigue en
  /// la lista, en el mismo lugar. Primero el sábado y luego el domingo; cada
  /// día por hora, luego por serie (de la mayor a la menor) y, al final, en
  /// el orden del archivo. Sin los pendientes de papeleta, suspendidos ni
  /// programados.
  List<Match> scoresheetsForReview(int round) {
    final list = [
      for (final m in matchesOf(round: round))
        if (m.hasScore &&
            (m.status == MatchStatus.pendingValidation ||
                m.status == MatchStatus.finished))
          m,
    ];
    final order = {for (var i = 0; i < list.length; i++) list[i]: i};
    int serieOrder(Match m) => serie(m.serieId)?.order ?? 1 << 20;
    return list
      ..sort((a, b) {
        if (a.saturday != b.saturday) return a.saturday ? -1 : 1;
        final byTime = minutesOf(a.time).compareTo(minutesOf(b.time));
        if (byTime != 0) return byTime;
        final bySerie = serieOrder(a).compareTo(serieOrder(b));
        return bySerie != 0 ? bySerie : order[a]!.compareTo(order[b]!);
      });
  }

  /// Papeletas por validar de toda la temporada (el "Por validar" del
  /// panel).
  int get pendingValidationCount =>
      matches.where((m) => m.status == MatchStatus.pendingValidation).length;

  /// Clubes con la inscripción inicial pendiente (DUMMY, ver
  /// [Club.inscriptionPending]), en el orden de [clubs].
  List<Club> get clubsWithPendingInscription =>
      [for (final c in clubs) if (c.inscriptionPending) c];

  /// Fechas que aún no tienen club en turno asignado, por número.
  List<Round> get roundsWithoutTurno =>
      [for (final r in rounds) if (r.turnoClubId == null) r]
        ..sort((a, b) => a.number.compareTo(b.number));
}
