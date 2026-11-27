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

  group('generador: árbitros de la fecha en carga', () {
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
        'la misma hora', () {
      final fieldOf = <String, String>{};
      final busy = <String>{};
      for (final m in ofRound(current)) {
        final ref = m.referee;
        if (ref == null) continue;
        final day = '$ref|${m.saturday}';
        expect(fieldOf.putIfAbsent(day, () => m.field), m.field,
            reason: '$ref en dos canchas (${m.id})');
        expect(busy.add('$day|${m.time}'), isTrue,
            reason: '$ref en dos partidos a la vez (${m.id})');
      }
    });

    test('los árbitros de la fecha en carga están marcados como dummy', () {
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
