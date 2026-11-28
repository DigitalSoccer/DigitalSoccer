import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/core/theme.dart';
import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/league_repository.dart';
import 'package:anfa_chiguayante/data/league_scope.dart';
import 'package:anfa_chiguayante/features/partido/partido_page.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Etapa 4: datos del turno y la papeleta (árbitros de la fecha en carga,
/// modelo `Scoresheet`, consultas de `LeagueData` y envío SIMULADO del
/// repositorio de muestra).
void main() {
  final json = jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
      as Map<String, dynamic>;
  final data = LeagueData.fromJson(json);
  final current = data.currentRound;
  final rawMatches = (json['partidos'] as List).cast<Map<String, dynamic>>();

  List<Match> ofRound(int round) => data.matchesOf(round: round);
  Match firstWith(MatchStatus status, {int? round, String? serieId}) =>
      data.matches.firstWhere((m) =>
          m.status == status &&
          (round == null || m.round == round) &&
          (serieId == null || m.serieId == serieId));

  final pending =
      firstWith(MatchStatus.pendingReport, round: current, serieId: 'primera');
  final sentInJson = firstWith(MatchStatus.pendingValidation);
  final suspended = firstWith(MatchStatus.suspended, round: current);
  final validated = firstWith(MatchStatus.finished, serieId: 'primera');

  /// Papeleta de [match]: 11 presentes por lado (el resto, ausentes), 2–1
  /// con goles, una amarilla por lado y una roja del local.
  Scoresheet sampleSheet(Match match, {String? report, DateTime? sentAt}) {
    final home = data.squad(match.homeId, match.serieId);
    final away = data.squad(match.awayId, match.serieId);
    return Scoresheet(
      matchId: match.id,
      homeGoals: 2,
      awayGoals: 1,
      home: [
        for (var i = 0; i < home.length; i++)
          ScoresheetLine(
            playerId: home[i].id,
            present: i < 11,
            goals: i == 8 ? 2 : 0,
            yellow: i == 3,
            red: i == 5,
          ),
      ],
      away: [
        for (var i = 0; i < away.length; i++)
          ScoresheetLine(
            playerId: away[i].id,
            present: i < 11,
            goals: i == 9 ? 1 : 0,
            yellow: i == 2,
          ),
      ],
      report: report,
      sentAt: sentAt,
    );
  }

  group('generador: árbitros', () {
    test('76 partidos: 1 por validar, 9 suspendidos y el resto pendientes',
        () {
      final list = ofRound(current);
      expect(list, hasLength(76));
      int count(MatchStatus s) => list.where((m) => m.status == s).length;
      expect(count(MatchStatus.pendingValidation), 1);
      expect(count(MatchStatus.suspended), 9);
      expect(count(MatchStatus.pendingReport), 66);
      expect(sentInJson.id, 'p1441');
    });

    test('pendientes y por validar tienen árbitro de la lista; suspendidos no',
        () {
      // La lista de árbitros es la misma de las fechas validadas.
      final known = {
        for (final m in data.matches)
          if (m.round <= data.validatedRounds && m.referee != null) m.referee!,
      };
      for (final m in ofRound(current)) {
        if (m.status == MatchStatus.suspended) {
          expect(m.referee, isNull, reason: m.id);
        } else {
          expect(m.referee, isNotNull, reason: m.id);
          expect(known, contains(m.referee), reason: m.id);
        }
      }
    });

    test('un árbitro, el mismo día, en una sola cancha y sin dos partidos a '
        'la misma hora (toda la temporada)', () {
      final fieldOf = <String, String>{};
      final busy = <String, String>{};
      var withReferee = 0;
      for (final m in data.matches) {
        final ref = m.referee;
        if (ref == null) continue;
        withReferee++;
        // Cada fecha es un fin de semana distinto: fecha + día = un día.
        final day = '$ref|${m.round}|${m.saturday}';
        expect(fieldOf.putIfAbsent(day, () => m.field), m.field,
            reason: '$ref en dos canchas (${m.id})');
        final clash = busy.putIfAbsent('$day|${m.time}', () => m.id);
        expect(clash, m.id,
            reason: '$ref en dos partidos a la vez ($clash y ${m.id})');
      }
      // No solo la fecha en carga: también las validadas.
      expect(withReferee, greaterThan(ofRound(current).length * 10));
    });

    test('las fechas validadas: los finalizados con árbitro; suspendidos y '
        'programados, sin', () {
      for (final m in data.matches.where((m) => m.round != current)) {
        if (m.status == MatchStatus.finished) {
          expect(m.referee, isNotNull, reason: m.id);
        } else {
          expect(m.referee, isNull, reason: '${m.id} ${m.status}');
        }
      }
    });

    test('un árbitro por cruce: dirige todas sus series; Honor, aparte', () {
      for (final round in {for (final m in data.matches) m.round}) {
        final ofCross = <String, Set<String>>{};
        final honor = <String>[];
        for (final m in data.matchesOf(round: round)) {
          final ref = m.referee;
          if (ref == null) continue;
          if (m.serieId == 'honor') {
            honor.add(ref);
          } else {
            (ofCross['${m.saturday}|${m.homeId}'] ??= {}).add(ref);
          }
        }
        for (final entry in ofCross.entries) {
          expect(entry.value, hasLength(1),
              reason: 'fecha $round, cruce ${entry.key}');
        }
        // Ningún árbitro en dos cruces ni en un cruce y Honor.
        final all = [for (final refs in ofCross.values) ...refs, ...honor];
        expect(all.toSet(), hasLength(all.length), reason: 'fecha $round');
      }
    });

    test('la papeleta por validar tiene el árbitro de su cruce', () {
      final cross = ofRound(current).where((m) =>
          m.homeId == sentInJson.homeId &&
          m.awayId == sentInJson.awayId &&
          m.serieId != 'honor');
      expect(cross, hasLength(data.series.length - 1));
      expect(sentInJson.referee, isNotNull);
      for (final m in cross) {
        expect(m.referee, sentInJson.referee, reason: m.id);
      }
    });

    test('los árbitros están marcados como dummy', () {
      final dummy = (json['origen'] as Map)['dummy'] as List;
      expect(dummy.any((d) => '$d'.startsWith('partidos.arbitro')), isTrue);
      expect(dummy.any((d) => '$d'.startsWith('partidos.eventos.min')), isTrue);
    });
  });

  group('modelo', () {
    test('Scoresheet: ida y vuelta por JSON', () {
      final sheet = sampleSheet(pending,
          report: 'Expulsado por juego brusco.',
          sentAt: DateTime(2026, 11, 8, 18, 30));
      final back = Scoresheet.fromJson(
          jsonDecode(jsonEncode(sheet.toJson())) as Map<String, dynamic>);
      expect(back.matchId, sheet.matchId);
      expect(back.homeGoals, 2);
      expect(back.awayGoals, 1);
      expect(back.home, sheet.home);
      expect(back.away, sheet.away);
      expect(back.report, 'Expulsado por juego brusco.');
      expect(back.sentAt, DateTime(2026, 11, 8, 18, 30));
    });

    test('Scoresheet sin informe ni hora: quedan en null', () {
      final sheet = sampleSheet(pending, report: '   ');
      expect(sheet.report, isNull);
      final back = Scoresheet.fromJson(
          jsonDecode(jsonEncode(sheet.toJson())) as Map<String, dynamic>);
      expect(back.report, isNull);
      expect(back.sentAt, isNull);
      expect(sheet.toJson().containsKey('informe'), isFalse);
      expect(sheet.toJson().containsKey('enviada'), isFalse);
    });

    test('un evento sin "min" no tiene minuto', () {
      final e = MatchEvent.fromJson({'tipo': 'gol', 'jugador': 'x'});
      expect(e.minute, isNull);
      expect(MatchEvent.fromJson({'min': 7, 'tipo': 'roja', 'jugador': 'x'})
          .minute, 7);
    });

    test('orden del resumen: por minuto y al final los sin minuto, en orden',
        () {
      const events = [
        MatchEvent(type: EventType.goal, playerId: 'a'),
        MatchEvent(minute: 50, type: EventType.goal, playerId: 'b'),
        MatchEvent(type: EventType.yellow, playerId: 'c'),
        MatchEvent(minute: 10, type: EventType.red, playerId: 'd'),
        MatchEvent(minute: 50, type: EventType.yellow, playerId: 'e'),
      ];
      expect(MatchEvent.chronological(events).map((e) => e.playerId),
          ['d', 'b', 'e', 'a', 'c']);
    });
  });

  group('consultas del turno', () {
    test('solo el club en turno llena las papeletas de la fecha en carga', () {
      final turno = data.round(current)!.turnoClubId!;
      expect(turno, 'ap');
      expect(data.canFillScoresheets('ap', current), isTrue);
      expect(data.canFillScoresheets('ap', current - 1), isFalse);
      expect(data.canFillScoresheets('ap', current + 1), isFalse);
      expect(data.canFillScoresheets('bo', current), isFalse);
      expect(data.canFillScoresheets(null, current), isFalse);
      // La cuenta de prueba "turno" es del club en turno.
      expect(testAccount('turno')['club'], turno);
    });

    test('qué partidos admiten una papeleta nueva', () {
      expect(data.canSubmitScoresheet(pending.id), isTrue);
      expect(data.canSubmitScoresheet(sentInJson.id), isFalse);
      expect(data.canSubmitScoresheet(suspended.id), isFalse);
      expect(data.canSubmitScoresheet(validated.id), isFalse);
      expect(
          data.canSubmitScoresheet(
              firstWith(MatchStatus.scheduled, round: current + 1).id),
          isFalse);
      expect(data.canSubmitScoresheet('no-existe'), isFalse);
    });

    test('plantel para la papeleta: del club y la serie, por número', () {
      final roster = data.roster(pending.homeId, pending.serieId);
      expect(roster, isNotEmpty);
      final numbers = [for (final r in roster) r.player.number];
      expect(numbers, [...numbers]..sort());
      expect(roster.every((r) =>
          r.player.clubId == pending.homeId &&
          r.player.serieId == pending.serieId), isTrue);
    });

    test('avance de carga por serie: recálculo desde el JSON crudo', () {
      for (final serie in data.series) {
        var sent = 0, total = 0;
        for (final raw in rawMatches) {
          if (raw['fecha'] != current || raw['serie'] != serie.id) continue;
          if (raw['estado'] == 'suspendido') continue;
          total++;
          if (raw['estado'] == 'por-validar' || raw['estado'] == 'finalizado') {
            sent++;
          }
        }
        expect(data.scoresheetProgress(current, serie.id),
            ScoresheetProgress(sent: sent, total: total),
            reason: serie.id);
      }
      // Primera: la papeleta por validar de 7 que se pueden llenar (8 menos
      // el suspendido).
      final primera = data.scoresheetProgress(current, 'primera');
      expect(primera.toString(), '1 de 7');
      expect(primera.complete, isFalse);
      // Una fecha validada está completa.
      expect(data.scoresheetProgress(current - 1, 'segunda').complete, isTrue);
    });

    test('papeleta del partido por validar del archivo, desde sus datos', () {
      final sheet = data.scoresheet(sentInJson.id)!;
      expect(sheet.homeGoals, sentInJson.homeGoals);
      expect(sheet.awayGoals, sentInJson.awayGoals);
      expect(sheet.homePresent, unorderedEquals(sentInJson.homeLineup));
      expect(sheet.awayPresent, unorderedEquals(sentInJson.awayLineup));
      // Todo el plantel de cada club, por número; los demás, ausentes.
      expect(sheet.home.map((l) => l.playerId),
          data.squad(sentInJson.homeId, 'primera').map((p) => p.id));
      expect(sheet.away.map((l) => l.playerId),
          data.squad(sentInJson.awayId, 'primera').map((p) => p.id));
      for (final line in sheet.lines) {
        final mine = sentInJson.events.where((e) => e.playerId == line.playerId);
        expect(line.goals, mine.where((e) => e.type == EventType.goal).length);
        expect(line.yellow, mine.any((e) => e.type == EventType.yellow));
        expect(line.red, mine.any((e) => e.type == EventType.red));
      }
      expect(sheet.report, isNull);
      expect(sheet.sentAt, isNull);
    });

    test('sin papeleta: pendiente, suspendido o programado', () {
      expect(data.scoresheet(pending.id), isNull);
      expect(data.scoresheet(suspended.id), isNull);
      expect(data.scoresheet('no-existe'), isNull);
      // Uno validado también tiene la suya (para el administrador).
      expect(data.scoresheet(validated.id), isNotNull);
    });
  });

  group('suspendidos por partido (suspendedForMatch)', () {
    /// Recálculo propio de la regla: expulsados del club en su último
    /// partido finalizado de la serie anterior a [m], si entre ese y [m] el
    /// club no jugó otro (por validar o pendiente); el turno y un suspendido
    /// no cumplen la fecha.
    Set<String> expected(Match m, String clubId) {
      final before = data.matches
          .where((x) =>
              x.serieId == m.serieId && x.involves(clubId) && x.round < m.round)
          .toList()
        ..sort((a, b) => a.round.compareTo(b.round));
      final finished =
          before.where((x) => x.status == MatchStatus.finished).toList();
      if (finished.isEmpty) return {};
      final last = finished.last;
      final playedSince = before.any((x) =>
          x.round > last.round &&
          (x.status == MatchStatus.pendingValidation ||
              x.status == MatchStatus.pendingReport));
      if (playedSince) return {};
      final lineup = last.homeId == clubId ? last.homeLineup : last.awayLineup;
      return {
        for (final e in last.events)
          if (e.type == EventType.red && lineup.contains(e.playerId))
            e.playerId,
      };
    }

    test('los pendientes de la fecha en carga con un expulsado en el partido '
        'anterior lo marcan', () {
      // Casos reales de los datos de muestra (expulsados en la fecha 20).
      const cases = {
        'p1468': ('sf', 'sf-primera-1'),
        'p1477': ('ua', 'ua-primera-3'),
        'p1482': ('ua', 'ua-femenina-3'),
        'p1485': ('ev', 'ev-infantil-2-3'),
        'p1501': ('mg', 'mg-juveniles-12'),
        'p1503': ('mg', 'mg-infantil-2-1'),
      };
      for (final MapEntry(key: id, value: (club, player)) in cases.entries) {
        final m = data.match(id)!;
        expect(m.status, MatchStatus.pendingReport, reason: id);
        expect(data.suspendedForMatch(id, club), {player}, reason: id);
        // Ya jugó (pendiente de papeleta): para la próxima fecha, cumplida.
        expect(data.suspendedPlayerIds(club, m.serieId), isEmpty, reason: id);
        expect(data.isSuspended(player), isFalse, reason: id);
      }
    });

    test('el turno no cumple la fecha: expulsado en la 19 y en turno en la '
        '20, cumple en la 21', () {
      final m = data.match('p1455')!; // Femenina, la juega uc
      expect(data.round(current - 1)!.turnoClubId, 'uc');
      expect(data.suspendedForMatch(m.id, 'uc'), {'uc-femenina-5'});
    });

    test('un partido sin expulsado previo no marca a nadie', () {
      final m = data.fixture(current, 'primera').firstWhere((m) =>
          m.status == MatchStatus.pendingReport &&
          expected(m, m.homeId).isEmpty &&
          expected(m, m.awayId).isEmpty);
      expect(data.suspendedForMatch(m.id, m.homeId), isEmpty);
      expect(data.suspendedForMatch(m.id, m.awayId), isEmpty);
      // Un club que no juega el partido, o un partido que no existe.
      final outsider = data.clubs.firstWhere((c) => !m.involves(c.id)).id;
      expect(data.suspendedForMatch(m.id, outsider), isEmpty);
      expect(data.suspendedForMatch('no-existe', m.homeId), isEmpty);
    });

    test('cumple la regla en todos los partidos de la temporada', () {
      for (final m in data.matches) {
        for (final club in [m.homeId, m.awayId]) {
          expect(data.suspendedForMatch(m.id, club), expected(m, club),
              reason: '${m.id} $club');
        }
      }
    });

    test('coherente con suspendedPlayerIds: en la próxima fecha da lo mismo',
        () {
      final next = data.matchesOf(round: data.nextRound);
      expect(next, isNotEmpty);
      for (final m in next) {
        for (final club in [m.homeId, m.awayId]) {
          expect(data.suspendedForMatch(m.id, club),
              data.suspendedPlayerIds(club, m.serieId),
              reason: '${m.id} $club');
        }
      }
    });

    test('en las fechas validadas, el expulsado no está en la alineación del '
        'partido en que cumple', () {
      var checked = 0;
      for (final m in data.matches.where((m) => m.homeLineup.isNotEmpty)) {
        for (final (club, lineup) in [
          (m.homeId, m.homeLineup),
          (m.awayId, m.awayLineup),
        ]) {
          final banned = data.suspendedForMatch(m.id, club);
          checked += banned.length;
          expect(banned.intersection(lineup.toSet()), isEmpty,
              reason: '${m.id} $club');
        }
      }
      expect(checked, greaterThan(0));
    });
  });

  group('revisión de la papeleta', () {
    Matcher rejected(String text) => throwsA(isA<ScoresheetRejected>()
        .having((e) => e.message, 'message', contains(text)));

    test('rechaza suspendido, ya enviado y fecha que no está en carga', () {
      expect(() => data.checkScoresheet(sampleSheet(suspended)),
          rejected('suspendido'));
      expect(() => data.checkScoresheet(sampleSheet(sentInJson)),
          rejected('ya se envió'));
      expect(() => data.checkScoresheet(sampleSheet(validated)),
          rejected('fecha $current'));
      expect(
          () => data.checkScoresheet(
              Scoresheet(matchId: 'no-existe', homeGoals: 0, awayGoals: 0)),
          rejected('No encontramos'));
    });

    test('rechaza datos que no calzan con el partido', () {
      final ok = sampleSheet(pending);
      Scoresheet edit({
        int? homeGoals,
        List<ScoresheetLine>? home,
      }) =>
          Scoresheet(
            matchId: ok.matchId,
            homeGoals: homeGoals ?? ok.homeGoals,
            awayGoals: ok.awayGoals,
            home: home ?? ok.home,
            away: ok.away,
          );

      expect(() => data.checkScoresheet(edit(homeGoals: -1)),
          rejected('negativo'));
      // Jugador de la visita en la lista del local.
      expect(() => data.checkScoresheet(edit(home: [...ok.home, ok.away.first])),
          rejected('no es del plantel'));
      expect(() => data.checkScoresheet(edit(home: [...ok.home, ok.home.first])),
          rejected('dos veces'));
      final absentScorer = ScoresheetLine(
          playerId: ok.home.last.playerId, present: false, goals: 1);
      expect(
          () => data.checkScoresheet(edit(
              home: [...ok.home.take(ok.home.length - 1), absentScorer])),
          rejected('no asistió'));
      // Goles de jugadores que no suman el marcador: solo se avisa (decisión
      // aprobada), no se rechaza.
      expect(() => data.checkScoresheet(edit(homeGoals: 1)), returnsNormally);
      expect(() => data.checkScoresheet(edit(homeGoals: 3)), returnsNormally);

      // En su lugar, el aviso.
      expect(data.scoresheetGoalWarnings(ok), isEmpty);
      final home = data.club(data.match(ok.matchId)!.homeId)!.name;
      expect(data.scoresheetGoalWarnings(edit(homeGoals: 1)),
          ['Los goles de $home suman 2; el marcador dice 1.']);
      expect(data.scoresheetGoalWarnings(edit(homeGoals: 3)),
          ['Los goles de $home suman 2; el marcador dice 3.']);
    });
  });

  group('papeleta aplicada (withScoresheet)', () {
    final sheet = sampleSheet(pending, report: 'Sin incidentes.');
    final after = data.withScoresheet(sheet);
    final applied = after.match(pending.id)!;

    test('el partido pasa a por validar con lo de la papeleta', () {
      expect(applied.status, MatchStatus.pendingValidation);
      expect(applied.homeGoals, 2);
      expect(applied.awayGoals, 1);
      expect(applied.referee, pending.referee);
      expect(applied.referee, isNotNull);
      expect(applied.homeLineup, sheet.homePresent);
      expect(applied.awayLineup, sheet.awayPresent);
      expect(applied.homeLineup, hasLength(11));
      expect(applied.events.every((e) => e.minute == null), isTrue);
      int count(EventType t) => applied.events.where((e) => e.type == t).length;
      expect(count(EventType.goal), 3);
      expect(count(EventType.yellow), 2);
      expect(count(EventType.red), 1);
      // Los goles de cada lado calzan con el marcador.
      final homeGoals = applied.events.where((e) =>
          e.type == EventType.goal && applied.homeLineup.contains(e.playerId));
      expect(homeGoals, hasLength(2));
      // Los datos originales no cambian.
      expect(data.match(pending.id)!.status, MatchStatus.pendingReport);
    });

    test('la papeleta guardada es la que se lee, con su informe', () {
      expect(after.scoresheet(pending.id), same(sheet));
      expect(after.scoresheet(pending.id)!.report, 'Sin incidentes.');
      expect(after.canSubmitScoresheet(pending.id), isFalse);
      expect(() => after.checkScoresheet(sheet),
          throwsA(isA<ScoresheetRejected>()));
    });

    test('el avance de la serie suma una', () {
      final before = data.scoresheetProgress(current, pending.serieId);
      expect(after.scoresheetProgress(current, pending.serieId),
          ScoresheetProgress(sent: before.sent + 1, total: before.total));
    });

    test('la tabla, las estadísticas y las suspensiones no cambian', () {
      for (final serie in data.series) {
        List<String> rows(LeagueData d) => [
              for (final r in d.standings(serie.id))
                '${r.position} ${r.club.id} ${r.played} ${r.won} ${r.drawn} '
                    '${r.lost} ${r.goalsFor} ${r.goalsAgainst} ${r.points}',
            ];
        expect(rows(after), rows(data), reason: serie.id);
        for (final club in data.clubsIn(serie.id)) {
          expect(after.suspendedPlayerIds(club.id, serie.id),
              data.suspendedPlayerIds(club.id, serie.id),
              reason: '${club.id} ${serie.id}');
        }
      }
      // Ni goleadores ni tarjetas: la roja de la papeleta no suspende hasta
      // que se valide.
      for (final line in sheet.lines) {
        final a = after.playerStats(line.playerId);
        final b = data.playerStats(line.playerId);
        expect([a.matches, a.goals, a.yellows, a.reds, a.suspended],
            [b.matches, b.goals, b.yellows, b.reds, b.suspended],
            reason: line.playerId);
        expect(a.attendance, b.attendance, reason: line.playerId);
      }
      final redCard = sheet.home.firstWhere((l) => l.red).playerId;
      expect(after.isSuspended(redCard), isFalse);
    });
  });

  group('repositorio de muestra: envío simulado', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SampleLeagueRepository.overrideSendingTimeForTesting(Duration.zero);
    });
    tearDown(() => SampleLeagueRepository.overrideSendingTimeForTesting(null));

    test('guarda en el teléfono, avisa y responde con los datos nuevos',
        () async {
      final repo = SampleLeagueRepository(DiskBundle());
      await repo.load();
      final seen = <LeagueData?>[];
      repo.latest.addListener(() => seen.add(repo.latest.value));

      await repo.submitScoresheet(sampleSheet(pending, report: 'Informe.'));

      expect(seen, hasLength(1));
      expect(repo.latest.value!.match(pending.id)!.status,
          MatchStatus.pendingValidation);
      // Desde la memoria, al instante.
      final fixture = repo.fixture(current, pending.serieId);
      expect(fixture, isA<SynchronousFuture<List<Match>>>());
      expect((await fixture).firstWhere((m) => m.id == pending.id).hasScore,
          isTrue);
      expect(repo.standings('primera'), isA<SynchronousFuture>());
      expect(repo.news(), isA<SynchronousFuture>());

      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(SampleLeagueRepository.storageKey)!;
      expect(saved, hasLength(1));
      expect(
          Scoresheet.fromJson(jsonDecode(saved.single) as Map<String, dynamic>)
              .report,
          'Informe.');
    });

    test('se aplica al volver a abrir la app', () async {
      final first = SampleLeagueRepository(DiskBundle());
      await first.load();
      await first.submitScoresheet(sampleSheet(pending));
      // Otra instancia (la app abierta de nuevo) con lo guardado.
      final reopened = await SampleLeagueRepository(DiskBundle()).load();
      final m = reopened.match(pending.id)!;
      expect(m.status, MatchStatus.pendingValidation);
      expect(m.homeGoals, 2);
      expect(m.events.every((e) => e.minute == null), isTrue);
      expect(reopened.scoresheet(pending.id)!.homeGoals, 2);
      // El JSON no cambia: sigue pendiente en el archivo.
      expect(data.match(pending.id)!.status, MatchStatus.pendingReport);
    });

    test('dos envíos a la vez de partidos distintos no se pisan', () async {
      final other = data.fixture(current, pending.serieId).firstWhere(
          (m) => m.id != pending.id && m.status == MatchStatus.pendingReport);
      final repo = SampleLeagueRepository(DiskBundle());
      await repo.load();

      // Sin esperar entre uno y otro.
      final a = repo.submitScoresheet(sampleSheet(pending));
      final b = repo.submitScoresheet(sampleSheet(other));
      await Future.wait([a, b]);

      final after = repo.latest.value!;
      expect(after.match(pending.id)!.status, MatchStatus.pendingValidation);
      expect(after.match(other.id)!.status, MatchStatus.pendingValidation);
      // La hora de envío se pone al enviar.
      expect(after.scoresheet(pending.id)!.sentAt, isNotNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList(SampleLeagueRepository.storageKey),
          hasLength(2));
    });

    test('una guardada que ya no calza se descarta y no se vuelve a guardar',
        () async {
      // Guardada para un partido suspendido: no se puede aplicar.
      SharedPreferences.setMockInitialValues({
        SampleLeagueRepository.storageKey: [
          jsonEncode(sampleSheet(suspended).toJson()),
        ],
      });
      final repo = SampleLeagueRepository(DiskBundle());
      await repo.load();
      await repo.submitScoresheet(sampleSheet(pending));
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(SampleLeagueRepository.storageKey)!;
      expect(saved, hasLength(1));
      expect(saved.single, contains(pending.id));
    });

    test('rechaza suspendido, duplicado y fecha que no está en carga',
        () async {
      final repo = SampleLeagueRepository(DiskBundle());
      await repo.load();
      final before = repo.latest.value;

      for (final m in [suspended, sentInJson, validated]) {
        await expectLater(repo.submitScoresheet(sampleSheet(m)),
            throwsA(isA<ScoresheetRejected>()), reason: m.id);
      }
      expect(repo.latest.value, same(before));

      await repo.submitScoresheet(sampleSheet(pending));
      await expectLater(
          repo.submitScoresheet(sampleSheet(pending)),
          throwsA(isA<ScoresheetRejected>()
              .having((e) => e.message, 'message', contains('ya se envió'))));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList(SampleLeagueRepository.storageKey),
          hasLength(1));
    });

    test('un envío en curso se puede esperar y no se repite', () async {
      SampleLeagueRepository.overrideSendingTimeForTesting(
          const Duration(milliseconds: 30));
      final repo = SampleLeagueRepository(DiskBundle());
      await repo.load();
      expect(repo.scoresheetSubmission(pending.id), isNull);

      final sending = repo.submitScoresheet(sampleSheet(pending));
      expect(repo.submittingScoresheets.value, {pending.id});
      expect(repo.scoresheetSubmission(pending.id), isNotNull);
      // Mientras se envía, el partido sigue pendiente.
      expect(repo.latest.value!.match(pending.id)!.status,
          MatchStatus.pendingReport);
      await expectLater(
          repo.submitScoresheet(sampleSheet(pending)),
          throwsA(isA<ScoresheetRejected>().having(
              (e) => e.message, 'message', contains('ya se está enviando'))));

      await repo.scoresheetSubmission(pending.id);
      await sending;
      await Future<void>.delayed(Duration.zero);
      expect(repo.scoresheetSubmission(pending.id), isNull);
      expect(repo.submittingScoresheets.value, isEmpty);
      expect(repo.latest.value!.match(pending.id)!.status,
          MatchStatus.pendingValidation);
    });

    test('un envío rechazado también deja de estar en curso', () async {
      final repo = SampleLeagueRepository(DiskBundle());
      await repo.load();
      await expectLater(repo.submitScoresheet(sampleSheet(suspended)),
          throwsA(isA<ScoresheetRejected>()));
      await Future<void>.delayed(Duration.zero);
      expect(repo.scoresheetSubmission(suspended.id), isNull);
      expect(repo.submittingScoresheets.value, isEmpty);
    });

    test('ignora lo guardado ilegible o que ya no calza', () async {
      SharedPreferences.setMockInitialValues({
        SampleLeagueRepository.storageKey: [
          'no es json',
          jsonEncode(sampleSheet(suspended).toJson()),
          jsonEncode(sampleSheet(pending).toJson()),
        ],
      });
      final loaded = await SampleLeagueRepository(DiskBundle()).load();
      expect(loaded.match(suspended.id)!.status, MatchStatus.suspended);
      expect(loaded.match(pending.id)!.status, MatchStatus.pendingValidation);
    });
  });

  group('repositorio de muestra: reiniciar demostración', () {
    final other = data.fixture(current, pending.serieId).firstWhere(
        (m) => m.id != pending.id && m.status == MatchStatus.pendingReport);

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SampleLeagueRepository.overrideSendingTimeForTesting(Duration.zero);
    });
    tearDown(() => SampleLeagueRepository.overrideSendingTimeForTesting(null));

    Future<List<String>?> savedSheets() async =>
        (await SharedPreferences.getInstance())
            .getStringList(SampleLeagueRepository.storageKey);

    /// Los partidos enviados desde el teléfono vuelven a como vienen en el
    /// archivo (y la papeleta del archivo, p1441, sigue por validar).
    void expectFileData(LeagueData d) {
      for (final m in [pending, other]) {
        expect(d.match(m.id)!.status, MatchStatus.pendingReport, reason: m.id);
        expect(d.match(m.id)!.hasScore, isFalse, reason: m.id);
        expect(d.scoresheet(m.id), isNull, reason: m.id);
        expect(d.canSubmitScoresheet(m.id), isTrue, reason: m.id);
      }
      expect(d.match(sentInJson.id)!.status, MatchStatus.pendingValidation);
      expect(d.scoresheetProgress(current, pending.serieId),
          data.scoresheetProgress(current, pending.serieId));
    }

    test('tras enviar dos papeletas, borra lo guardado y avisa con los datos '
        'del archivo', () async {
      final repo = SampleLeagueRepository(DiskBundle());
      await repo.load();
      await repo.submitScoresheet(sampleSheet(pending));
      await repo.submitScoresheet(sampleSheet(other));
      expect(await savedSheets(), hasLength(2));
      final sent = repo.latest.value!;
      expect(sent.match(pending.id)!.status, MatchStatus.pendingValidation);

      final seen = <LeagueData?>[];
      repo.latest.addListener(() => seen.add(repo.latest.value));
      await repo.resetDemo();

      expect(await savedSheets(), isNull);
      expect(seen, hasLength(1));
      expect(seen.single, same(repo.latest.value));
      expect(seen.single, isNot(same(sent)));
      expectFileData(repo.latest.value!);
      // Desde la memoria, ya limpio.
      final fixture = await repo.fixture(current, pending.serieId);
      expect(fixture.firstWhere((m) => m.id == pending.id).status,
          MatchStatus.pendingReport);
    });

    test('con una sola papeleta: una nueva instancia ya no la ve', () async {
      final repo = SampleLeagueRepository(DiskBundle());
      await repo.load();
      await repo.submitScoresheet(sampleSheet(pending));
      await repo.resetDemo();

      // La app abierta de nuevo.
      final reopened = SampleLeagueRepository(DiskBundle());
      expectFileData(await reopened.load());
      expect(await savedSheets(), isNull);
    });

    test('después de reiniciar se puede volver a enviar', () async {
      final repo = SampleLeagueRepository(DiskBundle());
      await repo.load();
      await repo.submitScoresheet(sampleSheet(pending));
      await repo.resetDemo();

      await repo.submitScoresheet(sampleSheet(pending, report: 'Otra vez.'));
      expect(repo.latest.value!.match(pending.id)!.status,
          MatchStatus.pendingValidation);
      final saved = (await savedSheets())!;
      expect(saved, hasLength(1));
      expect(saved.single, contains('Otra vez.'));
    });

    test('un envío en curso al reiniciar no reaparece después', () async {
      SampleLeagueRepository.overrideSendingTimeForTesting(
          const Duration(milliseconds: 30));
      final repo = SampleLeagueRepository(DiskBundle());
      await repo.load();

      final sending = repo.submitScoresheet(sampleSheet(pending));
      expect(repo.submittingScoresheets.value, {pending.id});
      // Sin esperar el envío.
      await repo.resetDemo();
      await sending; // terminó (bien) antes de que el reinicio limpiara
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(repo.submittingScoresheets.value, isEmpty);
      expect(repo.scoresheetSubmission(pending.id), isNull);
      expectFileData(repo.latest.value!);
      expect(await savedSheets(), isNull);
      expectFileData(await SampleLeagueRepository(DiskBundle()).load());
    });

    test('un envío que empieza mientras se reinicia tampoco reaparece',
        () async {
      SampleLeagueRepository.overrideSendingTimeForTesting(
          const Duration(milliseconds: 30));
      final repo = SampleLeagueRepository(DiskBundle());
      await repo.load();

      final first = repo.submitScoresheet(sampleSheet(pending));
      final reset = repo.resetDemo();
      // El reinicio aún espera al primero: llega otro envío.
      await Future<void>.delayed(const Duration(milliseconds: 10));
      final second = repo.submitScoresheet(sampleSheet(other));
      await Future.wait([first, second, reset]);

      expectFileData(repo.latest.value!);
      expect(await savedSheets(), isNull);
      expectFileData(await SampleLeagueRepository(DiskBundle()).load());
    });

    test('una carga en curso al reiniciar no trae de vuelta lo guardado',
        () async {
      SharedPreferences.setMockInitialValues({
        SampleLeagueRepository.storageKey: [
          jsonEncode(sampleSheet(pending).toJson()),
        ],
      });
      final repo = SampleLeagueRepository(DiskBundle());
      // Sin esperar la carga (p. ej. al abrir la app).
      final loading = repo.load();
      await repo.resetDemo();
      await loading;
      expectFileData(repo.latest.value!);
      expect(await savedSheets(), isNull);

      // Lo mismo con el archivo ya leído (p. ej. "Reintentar" justo antes
      // de reiniciar): la carga vieja lee lo guardado antes del reinicio.
      await repo.submitScoresheet(sampleSheet(pending));
      final again = repo.load();
      await repo.resetDemo();
      await again;
      expectFileData(repo.latest.value!);
      expect(await savedSheets(), isNull);

      // Tampoco vuelve con el próximo envío (que guarda todo lo de memoria).
      await repo.submitScoresheet(sampleSheet(other));
      final saved = (await savedSheets())!;
      expect(saved, hasLength(1));
      expect(saved.single, contains(other.id));
      final reopened = await SampleLeagueRepository(DiskBundle()).load();
      expect(reopened.match(pending.id)!.status, MatchStatus.pendingReport);
    });

    test('sin nada enviado, reiniciar deja los datos del archivo', () async {
      final repo = SampleLeagueRepository(DiskBundle());
      await repo.resetDemo();
      expectFileData(repo.latest.value!);
    });
  });

  group('la app se actualiza tras enviar', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SampleLeagueRepository.overrideSendingTimeForTesting(Duration.zero);
    });
    tearDown(() => SampleLeagueRepository.overrideSendingTimeForTesting(null));

    testWidgets('el detalle abierto pasa a POR VALIDAR, sin minutos y sin '
        'errores', (tester) async {
      phone(tester, const Size(390, 2400));
      final repo = SampleLeagueRepository(DiskBundle());
      await tester.runAsync(() async {
        await tester.pumpWidget(MaterialApp(
          theme: buildAppTheme(),
          home: LeagueLoader(
            repository: repo,
            loading: const SizedBox.shrink(),
            // Abierto con el partido viejo (pendiente).
            child: PartidoPage(match: pending),
          ),
        ));
        for (var i = 0; i < 10 && repo.latest.value == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await tester.pumpAndSettle();
      expect(find.text('PENDIENTE'), findsOneWidget);

      await tester.runAsync(() => repo.submitScoresheet(sampleSheet(pending)));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('POR VALIDAR'), findsOneWidget);
      expect(find.text('2 – 1'), findsOneWidget);
      expect(find.text(pending.referee!), findsOneWidget);
      // Goles y tarjetas en el resumen, sin minuto (ni "12'" ni "null'").
      expect(find.text('Gol'), findsNWidgets(3));
      expect(find.text('Tarjeta amarilla'), findsNWidgets(2));
      expect(find.text('Tarjeta roja'), findsOneWidget);
      expect(
          find.byWidgetPredicate((w) =>
              w is Text && RegExp(r"^(\d+|null)'$").hasMatch(w.data ?? '')),
          findsNothing);

      await tester.tap(find.text('Alineaciones'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('evento sin minuto a 320 px sin desbordes', (tester) async {
      phone(tester, const Size(320, 2400));
      final after = data.withScoresheet(sampleSheet(pending));
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: LeagueScope(
          data: after,
          repository: SampleLeagueRepository(DiskBundle()),
          child: PartidoPage(match: after.match(pending.id)!),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('POR VALIDAR'), findsOneWidget);
    });
  });
}
