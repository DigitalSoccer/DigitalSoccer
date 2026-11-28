import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/core/session.dart';
import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:flutter_test/flutter_test.dart';

/// Coherencia de los datos de muestra (ver tool/generate_sample_data.dart):
/// la tabla cuadra con los resultados y con los puntos reales, un club no
/// juega dos veces en la misma fecha y el club en turno descansa.
void main() {
  late Map<String, dynamic> json;
  late LeagueData data;

  setUpAll(() {
    json = jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
        as Map<String, dynamic>;
    data = LeagueData.fromJson(json);
  });

  test('17 clubes, 10 series y 34 fechas', () {
    expect(data.clubs, hasLength(17));
    expect(data.series.map((s) => s.name), [
      'Honor', 'Primera', 'Segunda', 'Senior', 'S. Senior', 'H. Ortiz',
      'Femenina', 'Juveniles', '1° Infantil', '2° Infantil',
    ]);
    expect(data.rounds, hasLength(34));
  });

  test('cada fecha: 8 partidos por serie, nadie repite y el turno descansa',
      () {
    for (final round in data.rounds) {
      for (final serie in data.series) {
        final list = data.matchesOf(round: round.number, serieId: serie.id);
        final clubs = <String>{};
        for (final m in list) {
          expect(clubs.add(m.homeId), isTrue, reason: 'f${round.number}');
          expect(clubs.add(m.awayId), isTrue, reason: 'f${round.number}');
        }
        expect(clubs, isNot(contains(round.restingClubId)));
        if (serie.id != 'honor') {
          expect(list, hasLength(8), reason: '${serie.id} f${round.number}');
        }
      }
    }
  });

  test('Honor es un campeonato de 10 equipos (los 0 no tienen equipo)', () {
    final honor = data.clubsIn('honor').map((c) => c.id).toSet();
    expect(honor, hasLength(10));
    for (final m in data.matchesOf(serieId: 'honor')) {
      expect(honor, containsAll([m.homeId, m.awayId]));
    }
  });

  test('la tabla calculada cuadra con los puntos REALES de 4 series', () {
    final real = json['puntosReales'] as Map<String, dynamic>;
    for (final entry in real.entries) {
      final table = data.standings(entry.key);
      for (final club in (entry.value as Map<String, dynamic>).entries) {
        final row = table.where((r) => r.club.id == club.key).firstOrNull;
        if (entry.key == 'honor' && club.value == 0) {
          expect(row, isNull, reason: '${club.key} sin equipo en Honor');
        } else {
          expect(row?.points, club.value, reason: '${entry.key} ${club.key}');
        }
      }
    }
  });

  test('la tabla cuadra con un recálculo independiente desde los marcadores',
      () {
    // Recalcula desde el JSON crudo (sin LeagueData): solo partidos
    // finalizados, 3 puntos por triunfo y 1 por empate.
    for (final serie in data.series) {
      final expected = <String, List<int>>{}; // pj, v, e, d, gf, gc, pts
      for (final raw in (json['partidos'] as List).cast<Map<String, dynamic>>()) {
        if (raw['serie'] != serie.id || raw['estado'] != 'finalizado') continue;
        final hg = raw['golesLocal'] as int, ag = raw['golesVisita'] as int;
        for (final (club, gf, gc) in [
          (raw['local'] as String, hg, ag),
          (raw['visita'] as String, ag, hg),
        ]) {
          final t = expected.putIfAbsent(club, () => List.filled(7, 0));
          t[0]++;
          t[gf > gc ? 1 : gf == gc ? 2 : 3]++;
          t[4] += gf;
          t[5] += gc;
          t[6] += gf > gc ? 3 : gf == gc ? 1 : 0;
        }
      }
      for (final row in data.standings(serie.id)) {
        final t = expected[row.club.id] ?? List.filled(7, 0);
        expect(
          [row.played, row.won, row.drawn, row.lost, row.goalsFor,
            row.goalsAgainst, row.points],
          t,
          reason: '${serie.id} ${row.club.id}',
        );
      }
    }
  });

  test('cada fila de la tabla es coherente (PJ, V/E/D, puntos y goles)', () {
    for (final serie in data.series) {
      final table = data.standings(serie.id);
      var gf = 0, gc = 0;
      for (final r in table) {
        expect(r.played, r.won + r.drawn + r.lost);
        expect(r.points, r.won * 3 + r.drawn);
        gf += r.goalsFor;
        gc += r.goalsAgainst;
      }
      expect(gf, gc, reason: serie.id);
      // Posiciones compartidas con puntos iguales.
      for (final r in table) {
        expect(r.position,
            1 + table.where((o) => o.points > r.points).length);
      }
    }
  });

  test('los goles de cada partido coinciden con sus eventos', () {
    // Validados y por validar: los dos tienen papeleta y se muestran en el
    // detalle del partido.
    final withReport = data.matches.where((m) =>
        m.status == MatchStatus.finished ||
        m.status == MatchStatus.pendingValidation);
    expect(
        withReport.where((m) => m.status == MatchStatus.pendingValidation),
        isNotEmpty);
    for (final m in withReport) {
      final goals = m.events.where((e) => e.type == EventType.goal);
      final home = goals.where((e) => m.homeLineup.contains(e.playerId)).length;
      final away = goals.where((e) => m.awayLineup.contains(e.playerId)).length;
      expect(home, m.homeGoals, reason: m.id);
      expect(away, m.awayGoals, reason: m.id);
      // Todo evento es de un jugador presente en el partido.
      for (final e in m.events) {
        expect([...m.homeLineup, ...m.awayLineup], contains(e.playerId));
      }
    }
  });

  test('las alineaciones son de jugadores del club y la serie', () {
    for (final m in data.matches.where((m) => m.status == MatchStatus.finished)) {
      for (final id in m.homeLineup) {
        final p = data.player(id)!;
        expect((p.clubId, p.serieId), (m.homeId, m.serieId));
      }
      for (final id in m.awayLineup) {
        final p = data.player(id)!;
        expect((p.clubId, p.serieId), (m.awayId, m.serieId));
      }
    }
  });

  test('estados: 1–20 jugadas, 21 en carga, 22 en adelante programadas', () {
    for (final m in data.matches) {
      if (m.round <= data.validatedRounds) {
        expect(m.status, anyOf(MatchStatus.finished, MatchStatus.suspended));
      } else if (m.round == data.currentRound) {
        expect(m.status, isNot(MatchStatus.finished));
      } else {
        expect(m.status, MatchStatus.scheduled);
      }
    }
    final current = data.matchesOf(round: data.currentRound);
    expect(current.where((m) => m.status == MatchStatus.pendingValidation),
        hasLength(1));
    expect(current.any((m) => m.status == MatchStatus.suspended), isTrue);
  });

  test('las últimas fechas aún no tienen turno asignado', () {
    expect(data.rounds.where((r) => r.turnoClubId == null).map((r) => r.number),
        [31, 32, 33, 34]);
  });

  test('las estadísticas del jugador salen de los partidos', () {
    final account = data.users.firstWhere((u) => u.profile == Profile.subscriber);
    final stats = data.playerStats(account.playerId!);
    final present = stats.attendance.where((a) => a.$2).length;
    expect(stats.matches, present);
    expect(stats.attendance, isNotEmpty);
  });

  group('detalle del equipo (Club)', () {
    test('redes opcionales: algunos clubes, algunos con una sola, ficticias',
        () {
      final raw = (json['clubes'] as List).cast<Map<String, dynamic>>();
      // Solo los clubes con redes llevan la clave en el JSON.
      final withKey = raw.where((c) => c.containsKey('redes')).length;
      expect(data.clubs.where((c) => c.hasSocial), hasLength(withKey));

      final counts = data.clubs.map((c) => c.socialLinks.length).toList();
      expect(counts, contains(0), reason: 'clubes sin redes');
      expect(counts, contains(1), reason: 'clubes con una sola red');
      expect(counts, contains(SocialNetwork.values.length),
          reason: 'clubes con todas las redes');

      for (final club in data.clubs) {
        // Orden del mockup: Facebook antes que Instagram.
        expect(club.socialLinks.map((l) => l.network.index).toList(),
            [...club.socialLinks.map((l) => l.network.index)]..sort(),
            reason: club.id);
        for (final link in club.socialLinks) {
          final uri = Uri.parse(link.url);
          expect(uri.scheme, 'https', reason: link.url);
          expect(uri.host, 'example.com', reason: 'URL ficticia: ${link.url}');
        }
      }
      // Bdo. O'Higgins tiene las dos, como el mockup.
      expect(data.club('bo')!.socialLinks.map((l) => l.label),
          ['Facebook', 'Instagram']);
    });

    test('las redes están marcadas como dummy en "origen"', () {
      final origin = json['origen'] as Map<String, dynamic>;
      final dummy = (origin['dummy'] as List).join(' ');
      final real = (origin['real'] as List).join(' ');
      expect(dummy, contains('clubes.redes'));
      expect(real, isNot(contains('redes')));
    });

    test('un club sin redes o con una vacía no muestra botones', () {
      final base = {
        'id': 'x', 'nombre': 'X', 'iniciales': 'X', 'color': '#000000',
      };
      expect(Club.fromJson(base).socialLinks, isEmpty);
      final one = Club.fromJson({
        ...base,
        'redes': {'facebook': ' ', 'instagram': 'https://example.com/i'},
      });
      expect(one.socialLinks.map((l) => l.network), [SocialNetwork.instagram]);
    });

    test('series del club en el orden de los chips', () {
      for (final club in data.clubs) {
        final ids = data.seriesOf(club.id).map((s) => s.id).toList();
        expect(ids.toSet(), club.seriesIds.toSet(), reason: club.id);
        expect(ids, [
          for (final s in data.series)
            if (club.seriesIds.contains(s.id)) s.id,
        ]);
        // Tiene plantel en cada una de sus series.
        for (final id in ids) {
          expect(data.roster(club.id, id), isNotEmpty, reason: '${club.id} $id');
        }
      }
      expect(data.seriesOf('bo'), hasLength(10));
      expect(data.seriesOf('et').map((s) => s.id), isNot(contains('honor')));
      expect(data.seriesOf('no-existe'), isEmpty);
    });

    test('el resumen del club sale de la tabla calculada', () {
      for (final serie in data.series) {
        final table = data.standings(serie.id);
        for (final club in data.clubs) {
          final summary = data.clubSummary(club.id, serie.id);
          final row = data.standingOf(serie.id, club.id);
          if (row == null) {
            expect(summary, isNull, reason: '${club.id} sin equipo');
            continue;
          }
          expect(summary!.position, row.position);
          expect(summary.points, row.points);
          expect(summary.teams, table.length);
          final best = table.map((r) => r.points).reduce((a, b) => a > b ? a : b);
          expect(summary.pointsBehindLeader, best - row.points);
          expect(summary.isLeader, row.points == best);
          expect(summary.hasPlayed, row.played > 0);
        }
      }
      // Ejemplo del mockup: 1ª Adulta de Bdo. O'Higgins con 36 puntos REALES.
      final bo = data.clubSummary('bo', 'primera')!;
      final realPrimera =
          (json['puntosReales'] as Map<String, dynamic>)['primera'] as Map;
      expect(bo.points, realPrimera['bo']);
      expect(bo.pointsBehindLeader, (realPrimera.values.cast<int>().toList()
            ..sort()).last - bo.points);
    });

    test('plantel por número, del club y la serie, sin repetir', () {
      for (final club in data.clubs) {
        for (final serie in data.seriesOf(club.id)) {
          final roster = data.roster(club.id, serie.id);
          final numbers = roster.map((e) => e.player.number).toList();
          expect(numbers, [...numbers]..sort());
          expect(numbers.toSet(), hasLength(numbers.length));
          for (final e in roster) {
            expect((e.player.clubId, e.player.serieId), (club.id, serie.id));
          }
        }
      }
    });

    test('suspendidos: recálculo independiente desde el JSON crudo', () {
      // Recorre los partidos de cada equipo en orden de fecha: una roja en
      // un partido finalizado deja al jugador suspendido; el castigo se
      // cumple en el siguiente partido JUGADO (por validar o pendiente de
      // papeleta). Descansar o un partido suspendido no lo cumplen.
      final raw = (json['partidos'] as List)
          .cast<Map<String, dynamic>>()
          .toList()
        ..sort((a, b) => (a['fecha'] as int).compareTo(b['fecha'] as int));
      final pending = <String, Set<String>>{};
      for (final m in raw) {
        for (final (club, lineupKey) in [
          (m['local'], 'alineacionLocal'),
          (m['visita'], 'alineacionVisita'),
        ]) {
          final key = '$club|${m['serie']}';
          switch (m['estado']) {
            case 'finalizado':
              final lineup = (m[lineupKey] as List).toSet();
              pending[key] = {
                for (final e in (m['eventos'] as List? ?? []).cast<Map>())
                  if (e['tipo'] == 'roja' && lineup.contains(e['jugador']))
                    e['jugador'] as String,
              };
            case 'por-validar' || 'pendiente':
              pending[key] = {};
          }
        }
      }
      final expected = {for (final s in pending.values) ...s};

      final actual = {
        for (final club in data.clubs)
          for (final serie in data.seriesOf(club.id))
            for (final e in data.roster(club.id, serie.id))
              if (e.suspended) e.player.id,
      };
      expect(actual, expected);
      for (final p in data.players) {
        final suspended = expected.contains(p.id);
        expect(data.isSuspended(p.id), suspended, reason: p.id);
        if (suspended) expect(data.playerStats(p.id).suspended, isTrue);
      }
    });

    test('la roja de la fecha validada se cumple en la fecha en carga', () {
      // Rojas de la última fecha validada cuyo equipo ya jugó la fecha en
      // carga (por validar o pendiente de papeleta): no salen "Suspendido".
      final served = <String>[];
      for (final m in data.matchesOf(round: data.validatedRounds)) {
        if (m.status != MatchStatus.finished) continue;
        for (final (club, lineup) in [
          (m.homeId, m.homeLineup),
          (m.awayId, m.awayLineup),
        ]) {
          final next = data
              .matchesOf(
                  round: data.currentRound, serieId: m.serieId, clubId: club)
              .firstOrNull;
          if (next == null ||
              (next.status != MatchStatus.pendingReport &&
                  next.status != MatchStatus.pendingValidation)) {
            continue;
          }
          for (final e in m.events) {
            if (e.type == EventType.red && lineup.contains(e.playerId)) {
              served.add(e.playerId);
            }
          }
        }
      }
      expect(served, isNotEmpty, reason: 'los datos traen este caso');
      for (final id in served) {
        expect(data.isSuspended(id), isFalse, reason: id);
        expect(data.playerStats(id).suspended, isFalse, reason: id);
      }
    });

    test('sigue suspendido si su equipo fue turno o su partido se suspendió',
        () {
      // Datos chicos armados aquí (no el archivo de muestra), para cubrir
      // los dos casos aunque los datos de muestra no los traigan.
      Map<String, Object?> match(
        String id,
        int round,
        String home,
        String away,
        String status, {
        List<String> homeLineup = const [],
        List<String> awayLineup = const [],
        List<String> reds = const [],
      }) =>
          {
            'id': id, 'fecha': round, 'serie': 'primera', 'local': home,
            'visita': away, 'dia': 'sab', 'hora': '16:00', 'estado': status,
            if (homeLineup.isNotEmpty) ...{
              'golesLocal': 0, 'golesVisita': 0,
              'alineacionLocal': homeLineup, 'alineacionVisita': awayLineup,
              'eventos': [
                for (final p in reds)
                  {'min': 50, 'tipo': 'roja', 'jugador': p},
              ],
            },
          };
      const clubs = ['a', 'b', 'c', 'd', 'e'];
      final small = LeagueData.fromJson({
        'meta': {'temporada': 2026, 'fechasValidadas': 1, 'fechaEnCarga': 2},
        'series': [
          {'id': 'primera', 'nombre': 'Primera', 'orden': 1},
        ],
        'clubes': [
          for (final c in clubs)
            {
              'id': c, 'nombre': c, 'iniciales': c, 'color': '#000000',
              'series': ['primera'],
            },
        ],
        'fechas': [
          {'numero': 1, 'sabado': '2026-06-20', 'domingo': '2026-06-21',
            'libre': 'e', 'turno': 'e'},
          {'numero': 2, 'sabado': '2026-06-27', 'domingo': '2026-06-28',
            'libre': 'a', 'turno': 'a'},
        ],
        'jugadores': [
          for (final c in clubs)
            for (var n = 1; n <= 2; n++)
              {'id': '$c$n', 'club': c, 'serie': 'primera', 'numero': n,
                'nombre': '$c$n'},
        ],
        'partidos': [
          // Fecha 1 (validada): rojas para a1, b1, c1 y d1.
          match('p1', 1, 'a', 'b', 'finalizado',
              homeLineup: ['a1', 'a2'], awayLineup: ['b1', 'b2'],
              reds: ['a1', 'b1']),
          match('p2', 1, 'c', 'd', 'finalizado',
              homeLineup: ['c1', 'c2'], awayLineup: ['d1', 'd2'],
              reds: ['c1', 'd1']),
          // Fecha 2 (en carga): a es el turno; b y c juegan (por validar,
          // con una roja aún no validada para c2); el de d se suspende.
          match('p3', 2, 'b', 'c', 'por-validar',
              homeLineup: ['b2'], awayLineup: ['c2'], reds: ['c2']),
          match('p4', 2, 'd', 'e', 'suspendido'),
        ],
      });

      expect(small.isSuspended('a1'), isTrue, reason: 'a fue el turno');
      expect(small.isSuspended('d1'), isTrue, reason: 'partido suspendido');
      expect(small.isSuspended('b1'), isFalse, reason: 'cumplió en la 2');
      expect(small.isSuspended('c1'), isFalse, reason: 'cumplió en la 2');
      expect(small.isSuspended('c2'), isFalse, reason: 'roja sin validar');
      expect(small.playerStats('a1').suspended, isTrue);
      expect(small.playerStats('b1').suspended, isFalse);
      expect(
          small.roster('d', 'primera').map((e) => (e.player.id, e.suspended)),
          [('d1', true), ('d2', false)]);

      // En los datos de muestra, un suspendido visible es de un club cuyo
      // partido de la fecha en carga se suspendió o que fue el turno.
      for (final club in data.clubs) {
        for (final serie in data.seriesOf(club.id)) {
          if (data.suspendedPlayerIds(club.id, serie.id).isEmpty) continue;
          final next = data
              .matchesOf(
                  round: data.currentRound, serieId: serie.id, clubId: club.id)
              .firstOrNull;
          expect(next == null || next.status == MatchStatus.suspended, isTrue,
              reason: '${club.id} ${serie.id}');
        }
      }
    });

    test('un expulsado no juega el partido siguiente de su equipo', () {
      final withLineups = data.matches
          .where((m) => m.homeLineup.isNotEmpty)
          .toList()
        ..sort((a, b) => a.round.compareTo(b.round));
      final banned = <String, Set<String>>{};
      for (final m in withLineups) {
        for (final (club, lineup) in [
          (m.homeId, m.homeLineup),
          (m.awayId, m.awayLineup),
        ]) {
          final key = '$club|${m.serieId}';
          expect(lineup.toSet().intersection(banned[key] ?? {}), isEmpty,
              reason: '${m.id} $club');
          banned[key] = {
            for (final e in m.events)
              if (e.type == EventType.red && lineup.contains(e.playerId))
                e.playerId,
          };
        }
      }
    });
  });

  test('cuentas de prueba para los perfiles del ingreso simulado', () {
    expect(data.users.map((u) => u.profile).toSet(),
        {Profile.subscriber, Profile.player, Profile.turno, Profile.admin});
    final turno = data.users.firstWhere((u) => u.profile == Profile.turno);
    expect(turno.clubId, data.round(data.currentRound)!.turnoClubId);
  });

  test('cuentas: RUT con puntos y guion, únicos al normalizarlos', () {
    final rut = RegExp(r'^\d{1,2}\.\d{3}\.\d{3}-[0-9kK]$');
    final seen = <String>{};
    for (final u in data.users) {
      expect(u.rut, matches(rut), reason: u.rut);
      // Igual que el ingreso: sin puntos, guion ni espacios, en minúsculas.
      expect(seen.add(SessionController.normalizeRut(u.rut)), isTrue,
          reason: 'RUT repetido: ${u.rut}');
      expect(u.password, isNotEmpty, reason: u.rut);
      expect(u.name, isNotEmpty, reason: u.rut);
    }
    // Las 4 de siempre y las 3 pedidas por Diego.
    expect(data.users, hasLength(7));
  });

  test('toda cuenta de turno es del club en turno de la fecha en carga', () {
    final turnoClub = data.round(data.currentRound)!.turnoClubId;
    final turnos = data.users.where((u) => u.profile == Profile.turno);
    expect(turnos, hasLength(2));
    for (final u in turnos) {
      expect(u.clubId, turnoClub, reason: u.rut);
      expect(data.canFillScoresheets(u.clubId, data.currentRound), isTrue);
    }
  });

  group('cuentas pedidas por Diego', () {
    UserAccount byRut(String rut) => data.users.firstWhere((u) => u.rut == rut);
    String clubNamed(String name) =>
        data.clubs.firstWhere((c) => c.name == name).id;

    test('la suscriptora ya no se llama Diego', () {
      final subscriber =
          data.users.firstWhere((u) => u.profile == Profile.subscriber);
      expect(subscriber.rut, '12.345.678-9');
      expect(subscriber.name, 'Matías');
    });

    test('Diego: jugador sin suscripción de Segunda de U.L. Carrera, con '
        'partidos, goles y tarjetas', () {
      final diego = byRut('15.555.555-5');
      expect(diego.password, 'diego');
      expect(diego.name, 'Diego');
      expect(diego.profile, Profile.player);
      expect(diego.subscribed, isFalse);
      expect(diego.clubId, clubNamed('U.L. Carrera'));

      final p = data.player(diego.playerId)!;
      expect(p.clubId, diego.clubId);
      expect(p.serieId, 'segunda');
      expect(p.name, 'Diego Fuentes R.');
      expect(data.squad(p.clubId, p.serieId), contains(p));
      // Mismo formato que los demás nombres: "Nombre Apellido I.".
      expect(p.name, matches(RegExp(r'^\S+ \S+ \S\.$')));
      final stats = data.playerStats(p.id);
      expect(stats.matches, greaterThan(0));
      expect(stats.goals, greaterThan(0));
      expect(stats.yellows, greaterThan(0));
      expect(stats.reds, 0);
      expect(stats.suspended, isFalse);
      expect(stats.attendance.where((a) => !a.$2), isNotEmpty,
          reason: 'faltó a alguna fecha: asistencia creíble');
    });

    test('Cesar: administrador, sin club ni jugador', () {
      final cesar = byRut('16.666.666-6');
      expect(cesar.password, 'cesar');
      expect(cesar.name, 'Cesar');
      expect(cesar.profile, Profile.admin);
      expect(cesar.clubId, isNull);
      expect(cesar.playerId, isNull);
      expect(cesar.subscribed, isFalse);
    });

    test('Roberto: turno de A. Prat (en turno en la fecha en carga), sin '
        'jugador', () {
      final roberto = byRut('17.777.777-7');
      expect(roberto.password, 'roberto');
      expect(roberto.name, 'Roberto');
      expect(roberto.profile, Profile.turno);
      expect(roberto.clubId, clubNamed('A. Prat'));
      expect(roberto.clubId, data.round(data.currentRound)!.turnoClubId);
      expect(roberto.playerId, isNull);
      expect(roberto.subscribed, isFalse);
      final raw = (json['usuarios'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((u) => u['rut'] == roberto.rut);
      expect(raw.containsKey('suscripcion'), isFalse);
    });
  });

  group('reglamento', () {
    test('documentos: URL ficticias, algunos con archivo y otros sin él', () {
      final withUrl = data.documents.where((d) => d.url != null).toList();
      expect(withUrl, isNotEmpty);
      expect(data.documents.where((d) => d.url == null), isNotEmpty);
      for (final d in withUrl) {
        expect(d.hasFile, isTrue);
        final uri = Uri.parse(d.url!);
        expect(uri.scheme, 'https', reason: d.url);
        expect(uri.host, 'example.com', reason: 'URL ficticia: ${d.url}');
      }
      // Sin archivo = sin la clave en el JSON.
      for (final raw
          in (json['documentos'] as List).cast<Map<String, dynamic>>()) {
        final doc = data.documents.firstWhere((d) => d.id == raw['id']);
        expect(raw.containsKey('url'), doc.hasFile, reason: doc.id);
      }
      final dummy = ((json['origen'] as Map)['dummy'] as List).join(' ');
      expect(dummy, contains('documentos.url'));
    });

    test('una URL vacía o con espacios se lee como sin archivo', () {
      RuleDocument parse(Object? url) => RuleDocument.fromJson({
            'id': 'x', 'titulo': 'X', 'actualizado': '2019-09-12',
            if (url != null) 'url': url,
          });
      expect(parse(null).url, isNull);
      expect(parse('   ').url, isNull);
      expect(parse(' https://example.com/a.pdf ').url,
          'https://example.com/a.pdf');
    });
  });

  group('perfil de jugador y suscripción', () {
    UserAccount account(Profile profile) =>
        data.users.firstWhere((u) => u.profile == profile);

    test('el jugador de cada cuenta es de su club', () {
      for (final u in data.users.where((u) => u.playerId != null)) {
        final p = data.player(u.playerId);
        expect(p, isNotNull, reason: u.rut);
        expect(p!.clubId, u.clubId, reason: u.rut);
        expect(data.club(p.clubId)!.seriesIds, contains(p.serieId));
      }
      expect(account(Profile.admin).playerId, isNull);
    });

    test('la cuenta de turno es jugador del club en turno, juega y no está '
        'suspendido', () {
      final turno = account(Profile.turno);
      final p = data.player(turno.playerId)!;
      expect(p.clubId, data.round(data.currentRound)!.turnoClubId);
      // De Primera: Inicio y "tu equipo" siguen en Primera para el turno.
      expect(p.serieId, 'primera');
      expect(data.squad(p.clubId, p.serieId), contains(p));
      final stats = data.playerStats(p.id);
      expect(stats.matches, greaterThan(0));
      expect(stats.suspended, isFalse);
      expect(data.isSuspended(p.id), isFalse);
    });

    test('la suscripción es coherente con el perfil', () {
      expect(account(Profile.subscriber).subscribed, isTrue);
      expect(account(Profile.player).subscribed, isFalse);
      expect(account(Profile.turno).subscribed, isFalse);
      expect(account(Profile.admin).subscribed, isFalse);

      // En el JSON, solo las cuentas con jugador llevan "suscripcion".
      for (final raw in (json['usuarios'] as List).cast<Map<String, dynamic>>()) {
        expect(raw.containsKey('suscripcion'), raw.containsKey('jugador'),
            reason: raw['rut'] as String);
        if (raw.containsKey('suscripcion')) {
          expect(raw['suscripcion'], anyOf('activa', 'ninguna'));
        }
      }
      final dummy = ((json['origen'] as Map)['dummy'] as List).join(' ');
      expect(dummy, contains('usuarios.suscripcion'));
      expect(dummy, contains('beneficios'));
    });

    test('sin "suscripcion" en el archivo, se deduce del perfil', () {
      UserAccount parse(String perfil, [String? sub]) => UserAccount.fromJson({
            'rut': '1-9', 'clave': 'x', 'nombre': 'x', 'perfil': perfil,
            if (sub != null) 'suscripcion': sub,
          });
      expect(parse('suscriptor').subscribed, isTrue);
      expect(parse('jugador').subscribed, isFalse);
      expect(parse('turno', 'activa').subscribed, isTrue);
      expect(parse('suscriptor', 'ninguna').subscribed, isFalse);
    });

    test('beneficios: los 4 del mockup Suscripción y 3 en el perfil', () {
      expect(data.benefits.map((b) => b.summary), [
        'Perfil personalizado con foto y estadísticas',
        'Historial de asistencia y tarjetas',
        'Terapia y tratamiento de lesiones',
        'Acceso a premios e incentivos',
      ]);
      expect(data.profileBenefits.map((b) => (b.title, b.detail)), [
        ('Perfil personalizado', 'Tu foto y tus estadísticas'),
        ('Terapia y tratamiento de lesiones',
            'Recursos para volver a la cancha'),
        ('Premios e incentivos', 'Acceso a los beneficios de la liga'),
      ]);
      expect(data.benefits.map((b) => b.id).toSet(),
          hasLength(data.benefits.length));
      for (final b in data.benefits) {
        expect(b.icon, isNotEmpty, reason: b.id);
        // Título y detalle solo en los que van al perfil.
        expect(b.title != null && b.detail != null, b.inProfile, reason: b.id);
        if (!b.inProfile) expect([b.title, b.detail], [null, null]);
      }
      expect(data.profileBenefits.map((b) => b.icon),
          ['persona', 'corazon', 'trofeo']);
    });
  });
}
