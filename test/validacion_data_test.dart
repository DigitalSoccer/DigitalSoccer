import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/league_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Etapa 5: datos del panel de la liga (validación SIMULADA de papeletas,
/// guardada en el teléfono, y consultas del panel de `LeagueData`).
void main() {
  final json =
      jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
          as Map<String, dynamic>;
  final data = LeagueData.fromJson(json);
  final current = data.currentRound;

  // La papeleta por validar del archivo: Leinenweber 0–3 Jackson (Primera).
  final fromFile = data.match('p1441')!;
  final pending = data.matches.firstWhere(
    (m) =>
        m.round == current &&
        m.serieId == 'primera' &&
        m.status == MatchStatus.pendingReport,
  );
  final other = data
      .fixture(current, 'primera')
      .firstWhere(
        (m) =>
            m.id != pending.id &&
            m.status == MatchStatus.pendingReport &&
            !m.involves(pending.homeId) &&
            !m.involves(pending.awayId),
      );
  final suspended = data.matches.firstWhere(
    (m) => m.round == current && m.status == MatchStatus.suspended,
  );
  final finished = data.matches.firstWhere(
    (m) => m.serieId == 'primera' && m.status == MatchStatus.finished,
  );
  final scheduled = data.matches.firstWhere(
    (m) => m.status == MatchStatus.scheduled,
  );

  /// Papeleta de [match]: 11 presentes por lado, 2–1, una amarilla por lado
  /// y una roja del local (el sexto del plantel).
  Scoresheet sampleSheet(Match match, {String? report}) {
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
    );
  }

  String redOf(Match match) => data.squad(match.homeId, match.serieId)[5].id;

  /// Tabla recalculada por su cuenta desde los partidos finalizados de
  /// [d] (sin [LeagueData.standings]): club -> (pj, pts, gf, gc).
  Map<String, (int, int, int, int)> recount(LeagueData d, String serieId) {
    final acc = {
      for (final c in d.clubsIn(serieId)) c.id: [0, 0, 0, 0],
    };
    for (final m in d.matches) {
      if (m.serieId != serieId || m.status != MatchStatus.finished) continue;
      for (final (id, gf, gc) in [
        (m.homeId, m.homeGoals!, m.awayGoals!),
        (m.awayId, m.awayGoals!, m.homeGoals!),
      ]) {
        final t = acc[id]!;
        t[0]++;
        t[1] += gf > gc
            ? 3
            : gf == gc
            ? 1
            : 0;
        t[2] += gf;
        t[3] += gc;
      }
    }
    return {
      for (final e in acc.entries)
        e.key: (e.value[0], e.value[1], e.value[2], e.value[3]),
    };
  }

  void expectTableMatchesRecount(LeagueData d, String serieId) {
    final expected = recount(d, serieId);
    final table = d.standings(serieId);
    expect(table, hasLength(expected.length));
    for (final r in table) {
      expect(
        (r.played, r.points, r.goalsFor, r.goalsAgainst),
        expected[r.club.id],
        reason: r.club.id,
      );
      expect(
        r.position,
        1 + table.where((o) => o.points > r.points).length,
        reason: r.club.id,
      );
    }
  }

  test('datos de ejemplo: p1441 es Leinenweber 0–3 Jackson, por validar', () {
    expect(fromFile.status, MatchStatus.pendingValidation);
    expect(fromFile.round, current);
    expect(fromFile.serieId, 'primera');
    expect((fromFile.homeId, fromFile.awayId), ('le', 'ja'));
    expect((fromFile.homeGoals, fromFile.awayGoals), (0, 3));
  });

  group('LeagueData: validar', () {
    test('canValidate: solo los por validar', () {
      expect(data.canValidate(fromFile.id), isTrue);
      for (final m in [pending, suspended, finished, scheduled]) {
        expect(data.canValidate(m.id), isFalse, reason: m.id);
      }
      expect(data.canValidate('no-existe'), isFalse);
      final sent = data.withScoresheet(sampleSheet(pending));
      expect(sent.canValidate(pending.id), isTrue);
      expect(sent.withValidation(pending.id).canValidate(pending.id), isFalse);
    });

    test('checkValidation: mensajes que se pueden mostrar', () {
      Matcher rejected(String text) => throwsA(
        isA<ScoresheetRejected>().having(
          (e) => e.message,
          'message',
          contains(text),
        ),
      );
      expect(
        () => data.checkValidation('no-existe'),
        rejected('No encontramos'),
      );
      expect(
        () => data.checkValidation(finished.id),
        rejected('ya está validada'),
      );
      expect(() => data.checkValidation(pending.id), rejected('aún no tiene'));
      expect(() => data.checkValidation(suspended.id), rejected('suspendido'));
      expect(
        () => data.checkValidation(scheduled.id),
        rejected('aún no se juega'),
      );
      expect(
        () => data.withValidation(finished.id),
        throwsA(isA<ScoresheetRejected>()),
      );
      data.checkValidation(fromFile.id); // no lanza
    });

    test('validar p1441: el partido queda finalizado con lo mismo y no '
        'cambia los datos de antes', () {
      final after = data.withValidation(fromFile.id);
      final m = after.match(fromFile.id)!;
      expect(m.status, MatchStatus.finished);
      expect((m.homeGoals, m.awayGoals), (0, 3));
      expect(m.homeLineup, fromFile.homeLineup);
      expect(m.awayLineup, fromFile.awayLineup);
      expect(m.events, same(fromFile.events));
      expect(m.referee, fromFile.referee);
      expect(data.match(fromFile.id)!.status, MatchStatus.pendingValidation);
      // El resto de los partidos, tal cual.
      for (final x in after.matches.where((x) => x.id != fromFile.id)) {
        expect(identical(x, data.match(x.id)), isTrue, reason: x.id);
      }
    });

    test('validar p1441 cambia la tabla de Primera: Jackson suma 3 y '
        'Leinenweber 0', () {
      final before = {for (final r in data.standings('primera')) r.club.id: r};
      final after = data.withValidation(fromFile.id);
      final rows = {for (final r in after.standings('primera')) r.club.id: r};

      final ja = rows['ja']!, le = rows['le']!;
      expect(ja.points, before['ja']!.points + 3);
      expect(le.points, before['le']!.points);
      expect(ja.played, before['ja']!.played + 1);
      expect(le.played, before['le']!.played + 1);
      expect(ja.won, before['ja']!.won + 1);
      expect(le.lost, before['le']!.lost + 1);
      expect(ja.goalsFor, before['ja']!.goalsFor + 3);
      expect(le.goalsAgainst, before['le']!.goalsAgainst + 3);
      expect(ja.goalDifference, before['ja']!.goalDifference + 3);
      // Los demás no cambian.
      for (final id in rows.keys.where((id) => id != 'ja' && id != 'le')) {
        expect(rows[id]!.points, before[id]!.points, reason: id);
        expect(rows[id]!.played, before[id]!.played, reason: id);
      }
      // La posición sale de la tabla nueva (compartida con puntos iguales).
      expect(
        ja.position,
        1 + rows.values.where((r) => r.points > ja.points).length,
      );
      expect(after.clubSummary('ja', 'primera')!.points, ja.points);
      expect(
        after.clubSummary('ja', 'primera')!.pointsBehindLeader,
        after.standings('primera').first.points - ja.points,
      );
      // Las otras series no cambian.
      expect(
        after.standings('segunda').map((r) => r.points),
        data.standings('segunda').map((r) => r.points),
      );
    });

    test('la tabla tras validar cuadra con un recálculo independiente', () {
      final after = data
          .withValidation(fromFile.id)
          .withScoresheet(sampleSheet(pending))
          .withValidation(pending.id);
      expectTableMatchesRecount(data, 'primera');
      expectTableMatchesRecount(after, 'primera');
      final ja = recount(after, 'primera')['ja']!;
      expect(ja.$2, recount(data, 'primera')['ja']!.$2 + 3);
    });

    test('validar p1441 cambia las estadísticas: goles, amarillas y '
        'asistencia de la fecha', () {
      final after = data.withValidation(fromFile.id);
      final scorer = 'ja-primera-6';
      final b = data.playerStats(scorer), a = after.playerStats(scorer);
      expect(a.goals, b.goals + 1);
      expect(a.yellows, b.yellows + 1);
      expect(a.matches, b.matches + 1);
      expect(b.attendance.any((e) => e.$1 == current), isFalse);
      expect(a.attendance.last, (current, true));
      expect(
        after.playerStats('ja-primera-15').goals,
        data.playerStats('ja-primera-15').goals + 1,
      );
      // Todo el plantel de Leinenweber suma la fecha a su asistencia: los
      // de la alineación como presentes y el resto como ausentes.
      for (final p in data.squad('le', 'primera')) {
        final b = data.playerStats(p.id), a = after.playerStats(p.id);
        final present = fromFile.homeLineup.contains(p.id);
        expect(a.attendance, [
          ...b.attendance,
          (current, present),
        ], reason: p.id);
        expect(a.matches, b.matches + (present ? 1 : 0), reason: p.id);
        expect(a.goals, b.goals, reason: p.id);
      }
    });

    test('una roja validada suspende para la próxima fecha; por validar, '
        'aún no', () {
      final red = redOf(pending);
      final sent = data.withScoresheet(sampleSheet(pending));
      expect(
        sent.suspendedPlayerIds(pending.homeId, 'primera'),
        isNot(contains(red)),
      );
      expect(sent.isSuspended(red), isFalse);

      final validated = sent.withValidation(pending.id);
      expect(
        validated.suspendedPlayerIds(pending.homeId, 'primera'),
        contains(red),
      );
      expect(validated.isSuspended(red), isTrue);
      expect(validated.playerStats(red).reds, data.playerStats(red).reds + 1);
      expect(validated.playerStats(red).suspended, isTrue);
      expect(
        validated
            .roster(pending.homeId, 'primera')
            .firstWhere((e) => e.player.id == red)
            .suspended,
        isTrue,
      );
      // Para un partido de la próxima fecha, la misma respuesta.
      final next = validated.nextMatch(pending.homeId, 'primera');
      if (next != null) {
        expect(
          validated.suspendedForMatch(next.id, pending.homeId),
          contains(red),
        );
      }
      // En la fecha en carga no cambia: la roja es de esa misma fecha.
      expect(
        validated.suspendedForMatch(pending.id, pending.homeId),
        data.suspendedForMatch(pending.id, pending.homeId),
      );
    });

    test('la papeleta validada se sigue entregando (la del teléfono, tal '
        'cual)', () {
      final sheet = sampleSheet(pending, report: 'Informe del turno.');
      final sentAt = DateTime(2026, 11, 28, 18);
      final withTime = Scoresheet(
        matchId: sheet.matchId,
        homeGoals: sheet.homeGoals,
        awayGoals: sheet.awayGoals,
        home: sheet.home,
        away: sheet.away,
        report: sheet.report,
        sentAt: sentAt,
      );
      final after = data.withScoresheet(withTime).withValidation(pending.id);
      final read = after.scoresheet(pending.id)!;
      expect(read.report, 'Informe del turno.');
      expect(read.sentAt, sentAt);
      expect(read.home, sheet.home);

      final file = data.withValidation(fromFile.id).scoresheet(fromFile.id)!;
      final before = data.scoresheet(fromFile.id)!;
      expect((file.homeGoals, file.awayGoals), (0, 3));
      expect(file.home, before.home);
      expect(file.away, before.away);
    });

    test('validar no cambia el avance de carga', () {
      final after = data.withValidation(fromFile.id);
      expect(
        after.scoresheetProgress(current, 'primera'),
        data.scoresheetProgress(current, 'primera'),
      );
    });
  });

  group('LeagueData: consultas del panel', () {
    test('scoresheetsForReview: en la fecha en carga, solo p1441', () {
      expect(data.scoresheetsForReview(current).map((m) => m.id), ['p1441']);
      expect(data.scoresheetsForReview(current + 1), isEmpty);
    });

    test('scoresheetsForReview: enviadas y validadas siguen en la lista, en '
        'orden de día, hora y serie', () {
      final after = data
          .withScoresheet(sampleSheet(pending))
          .withScoresheet(sampleSheet(other))
          .withValidation(fromFile.id)
          .withValidation(pending.id);
      final list = after.scoresheetsForReview(current);
      expect(list.map((m) => m.id).toSet(), {
        fromFile.id,
        pending.id,
        other.id,
      });
      expect(
        list.firstWhere((m) => m.id == fromFile.id).status,
        MatchStatus.finished,
      );
      expect(
        list.firstWhere((m) => m.id == pending.id).status,
        MatchStatus.finished,
      );
      expect(
        list.firstWhere((m) => m.id == other.id).status,
        MatchStatus.pendingValidation,
      );
      // Validar no cambia el orden.
      final sentOnly = data
          .withScoresheet(sampleSheet(pending))
          .withScoresheet(sampleSheet(other));
      expect(
        sentOnly.scoresheetsForReview(current).map((m) => m.id),
        list.map((m) => m.id),
      );
    });

    test('scoresheetsForReview: el orden con una fecha validada completa', () {
      final round = data.validatedRounds;
      final list = data.scoresheetsForReview(round);
      final expected = data
          .matchesOf(round: round)
          .where(
            (m) =>
                m.status == MatchStatus.finished ||
                m.status == MatchStatus.pendingValidation,
          );
      expect(list, hasLength(expected.length));
      expect(list.length, greaterThan(20));
      for (var i = 1; i < list.length; i++) {
        final a = list[i - 1], b = list[i];
        final key = [
          a.saturday ? 0 : 1,
          LeagueData.minutesOf(a.time),
          data.serie(a.serieId)!.order,
        ];
        final next = [
          b.saturday ? 0 : 1,
          LeagueData.minutesOf(b.time),
          data.serie(b.serieId)!.order,
        ];
        final cmp = key[0] != next[0]
            ? key[0].compareTo(next[0])
            : key[1] != next[1]
            ? key[1].compareTo(next[1])
            : key[2].compareTo(next[2]);
        expect(cmp, lessThanOrEqualTo(0), reason: '${a.id} antes de ${b.id}');
      }
      expect(list.every((m) => m.hasScore), isTrue);
    });

    test('pendingValidationCount: 1 en el archivo; sube al enviar y baja al '
        'validar', () {
      expect(data.pendingValidationCount, 1);
      final sent = data.withScoresheet(sampleSheet(pending));
      expect(sent.pendingValidationCount, 2);
      expect(sent.withValidation(fromFile.id).pendingValidationCount, 1);
      expect(
        sent
            .withValidation(fromFile.id)
            .withValidation(pending.id)
            .pendingValidationCount,
        0,
      );
    });

    test('clubsWithPendingInscription: los del archivo (Leinenweber y Shaub '
        'F.C.)', () {
      final expected = [
        for (final c in (json['clubes'] as List).cast<Map<String, dynamic>>())
          if (c['inscripcion'] == 'pendiente') c['id'],
      ];
      expect(data.clubsWithPendingInscription.map((c) => c.id), expected);
      expect(expected, ['le', 'sf']);
      expect(data.clubsWithPendingInscription.first.name, 'Leinenweber');
    });

    test('roundsWithoutTurno: las fechas 31 a 34', () {
      expect(data.roundsWithoutTurno.map((r) => r.number), [31, 32, 33, 34]);
      expect(
        data.roundsWithoutTurno.every((r) => r.turnoClubId == null),
        isTrue,
      );
    });
  });

  group('repositorio de muestra: validar', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SampleLeagueRepository.overrideSendingTimeForTesting(Duration.zero);
    });
    tearDown(() => SampleLeagueRepository.overrideSendingTimeForTesting(null));

    Future<List<String>?> savedValidations() async =>
        (await SharedPreferences.getInstance()).getStringList(
          SampleLeagueRepository.validationsKey,
        );
    Future<List<String>?> savedSheets() async =>
        (await SharedPreferences.getInstance()).getStringList(
          SampleLeagueRepository.storageKey,
        );

    test('validar p1441: avisa una vez, guarda y la tabla cambia', () async {
      final repo = SampleLeagueRepository(DiskBundle());
      await repo.load();
      final seen = <LeagueData?>[];
      repo.latest.addListener(() => seen.add(repo.latest.value));

      await repo.validateScoresheet(fromFile.id);

      expect(seen, hasLength(1));
      final after = repo.latest.value!;
      expect(after.match(fromFile.id)!.status, MatchStatus.finished);
      expect(
        after.standingOf('primera', 'ja')!.points,
        data.standingOf('primera', 'ja')!.points + 3,
      );
      expect(
        (await repo.standings('primera')),
        same(after.standings('primera')),
      );
      expect(await savedValidations(), [fromFile.id]);
      // Las papeletas enviadas no se tocan.
      expect(await savedSheets(), isNull);
    });

    test(
      'validar una papeleta enviada desde el teléfono: la roja suspende',
      () async {
        final repo = SampleLeagueRepository(DiskBundle());
        await repo.load();
        await repo.submitScoresheet(sampleSheet(pending, report: 'Informe.'));
        await repo.validateScoresheet(pending.id);

        final after = repo.latest.value!;
        expect(after.match(pending.id)!.status, MatchStatus.finished);
        expect(
          (
            after.match(pending.id)!.homeGoals,
            after.match(pending.id)!.awayGoals,
          ),
          (2, 1),
        );
        expect(after.scoresheet(pending.id)!.report, 'Informe.');
        expect(after.scoresheet(pending.id)!.sentAt, isNotNull);
        expect(after.isSuspended(redOf(pending)), isTrue);
        expect(
          after.standingOf('primera', pending.homeId)!.points,
          data.standingOf('primera', pending.homeId)!.points + 3,
        );
        expect(await savedValidations(), [pending.id]);
        expect(await savedSheets(), hasLength(1));
      },
    );

    test(
      'se aplica al volver a abrir la app (después de las papeletas)',
      () async {
        final first = SampleLeagueRepository(DiskBundle());
        await first.load();
        await first.submitScoresheet(sampleSheet(pending));
        await first.validateScoresheet(pending.id);
        await first.validateScoresheet(fromFile.id);

        final reopened = await SampleLeagueRepository(DiskBundle()).load();
        expect(reopened.match(pending.id)!.status, MatchStatus.finished);
        expect(reopened.match(fromFile.id)!.status, MatchStatus.finished);
        expect(reopened.pendingValidationCount, 0);
        expect(reopened.isSuspended(redOf(pending)), isTrue);
        expect(
          reopened.standingOf('primera', 'ja')!.points,
          data.standingOf('primera', 'ja')!.points + 3,
        );
        expectTableMatchesRecount(reopened, 'primera');
        // El archivo no cambia.
        expect(data.match(fromFile.id)!.status, MatchStatus.pendingValidation);
      },
    );

    test('rechaza no existente, no por validar y ya validada, sin avisar ni '
        'guardar', () async {
      final repo = SampleLeagueRepository(DiskBundle());
      await repo.load();
      final before = repo.latest.value;
      for (final id in ['no-existe', pending.id, finished.id, suspended.id]) {
        await expectLater(
          repo.validateScoresheet(id),
          throwsA(isA<ScoresheetRejected>()),
          reason: id,
        );
      }
      expect(repo.latest.value, same(before));
      expect(await savedValidations(), isNull);

      await repo.validateScoresheet(fromFile.id);
      await expectLater(
        repo.validateScoresheet(fromFile.id),
        throwsA(
          isA<ScoresheetRejected>().having(
            (e) => e.message,
            'message',
            contains('ya está validada'),
          ),
        ),
      );
      expect(await savedValidations(), [fromFile.id]);
    });

    test('una validación en curso no se repite y avisa en '
        'validatingScoresheets', () async {
      SampleLeagueRepository.overrideSendingTimeForTesting(
        const Duration(milliseconds: 30),
      );
      final repo = SampleLeagueRepository(DiskBundle());
      await repo.load();
      final changes = <Set<String>>[];
      repo.validatingScoresheets.addListener(
        () => changes.add(repo.validatingScoresheets.value),
      );

      final validating = repo.validateScoresheet(fromFile.id);
      expect(repo.validatingScoresheets.value, {fromFile.id});
      // Mientras tanto sigue por validar.
      expect(
        repo.latest.value!.match(fromFile.id)!.status,
        MatchStatus.pendingValidation,
      );
      await expectLater(
        repo.validateScoresheet(fromFile.id),
        throwsA(
          isA<ScoresheetRejected>().having(
            (e) => e.message,
            'message',
            contains('ya se está validando'),
          ),
        ),
      );

      await validating;
      await Future<void>.delayed(Duration.zero);
      expect(repo.validatingScoresheets.value, isEmpty);
      expect(changes, [
        {fromFile.id},
        <String>{},
      ]);
      expect(
        repo.latest.value!.match(fromFile.id)!.status,
        MatchStatus.finished,
      );
      expect(await savedValidations(), [fromFile.id]);
    });

    test('una validación rechazada también deja de estar en curso', () async {
      final repo = SampleLeagueRepository(DiskBundle());
      await repo.load();
      await expectLater(
        repo.validateScoresheet(pending.id),
        throwsA(isA<ScoresheetRejected>()),
      );
      await Future<void>.delayed(Duration.zero);
      expect(repo.validatingScoresheets.value, isEmpty);
      // Y se puede intentar de nuevo una vez enviada.
      await repo.submitScoresheet(sampleSheet(pending));
      await repo.validateScoresheet(pending.id);
      expect(
        repo.latest.value!.match(pending.id)!.status,
        MatchStatus.finished,
      );
    });

    test('sin cargar antes: valida igual', () async {
      final repo = SampleLeagueRepository(DiskBundle());
      await repo.validateScoresheet(fromFile.id);
      expect(
        repo.latest.value!.match(fromFile.id)!.status,
        MatchStatus.finished,
      );
    });

    test('dos validaciones a la vez no se pisan', () async {
      SampleLeagueRepository.overrideSendingTimeForTesting(
        const Duration(milliseconds: 20),
      );
      final repo = SampleLeagueRepository(DiskBundle());
      await repo.load();
      await repo.submitScoresheet(sampleSheet(pending));

      final a = repo.validateScoresheet(fromFile.id);
      final b = repo.validateScoresheet(pending.id);
      expect(repo.validatingScoresheets.value, {fromFile.id, pending.id});
      await Future.wait([a, b]);

      final after = repo.latest.value!;
      expect(after.match(fromFile.id)!.status, MatchStatus.finished);
      expect(after.match(pending.id)!.status, MatchStatus.finished);
      expect(after.pendingValidationCount, 0);
      expect((await savedValidations())!.toSet(), {fromFile.id, pending.id});
    });

    test('un envío y una validación a la vez no se pisan', () async {
      SampleLeagueRepository.overrideSendingTimeForTesting(
        const Duration(milliseconds: 20),
      );
      final repo = SampleLeagueRepository(DiskBundle());
      await repo.load();

      final sending = repo.submitScoresheet(sampleSheet(pending));
      final validating = repo.validateScoresheet(fromFile.id);
      await Future.wait([sending, validating]);

      final after = repo.latest.value!;
      expect(after.match(pending.id)!.status, MatchStatus.pendingValidation);
      expect(after.match(fromFile.id)!.status, MatchStatus.finished);
      final reopened = await SampleLeagueRepository(DiskBundle()).load();
      expect(reopened.match(pending.id)!.status, MatchStatus.pendingValidation);
      expect(reopened.match(fromFile.id)!.status, MatchStatus.finished);
    });

    test('una carga que se cruza con una validación no la pierde', () async {
      SampleLeagueRepository.overrideSendingTimeForTesting(
        const Duration(milliseconds: 30),
      );
      final repo = SampleLeagueRepository(DiskBundle());
      await repo.load();

      // La carga termina mientras se valida.
      final validating = repo.validateScoresheet(fromFile.id);
      await repo.load();
      await validating;
      expect(
        repo.latest.value!.match(fromFile.id)!.status,
        MatchStatus.finished,
      );

      // La validación termina mientras carga.
      SampleLeagueRepository.overrideSendingTimeForTesting(Duration.zero);
      await repo.submitScoresheet(sampleSheet(pending));
      final loading = repo.load();
      await repo.validateScoresheet(pending.id);
      await loading;
      final after = repo.latest.value!;
      expect(after.match(pending.id)!.status, MatchStatus.finished);
      expect(after.match(fromFile.id)!.status, MatchStatus.finished);
    });

    test(
      'ignora lo guardado que ya no calza y no lo vuelve a guardar',
      () async {
        SharedPreferences.setMockInitialValues({
          SampleLeagueRepository.validationsKey: [
            'no-existe',
            pending.id, // sin papeleta enviada: sigue pendiente
            finished.id, // ya validada en el archivo
            fromFile.id,
          ],
        });
        final repo = SampleLeagueRepository(DiskBundle());
        final loaded = await repo.load();
        expect(loaded.match(fromFile.id)!.status, MatchStatus.finished);
        expect(loaded.match(pending.id)!.status, MatchStatus.pendingReport);

        await repo.submitScoresheet(sampleSheet(other));
        await repo.validateScoresheet(other.id);
        expect(await savedValidations(), [fromFile.id, other.id]);
      },
    );

    test(
      'una validación de una papeleta descartada también se descarta',
      () async {
        SharedPreferences.setMockInitialValues({
          // Papeleta guardada para un suspendido: no calza y se descarta.
          SampleLeagueRepository.storageKey: [
            jsonEncode(sampleSheet(suspended).toJson()),
          ],
          SampleLeagueRepository.validationsKey: [suspended.id],
        });
        final loaded = await SampleLeagueRepository(DiskBundle()).load();
        expect(loaded.match(suspended.id)!.status, MatchStatus.suspended);
        expect(loaded.pendingValidationCount, 1);
      },
    );
  });

  group('repositorio de muestra: reiniciar deshace las validaciones', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SampleLeagueRepository.overrideSendingTimeForTesting(Duration.zero);
    });
    tearDown(() => SampleLeagueRepository.overrideSendingTimeForTesting(null));

    Future<List<String>?> savedValidations() async =>
        (await SharedPreferences.getInstance()).getStringList(
          SampleLeagueRepository.validationsKey,
        );
    Future<List<String>?> savedSheets() async =>
        (await SharedPreferences.getInstance()).getStringList(
          SampleLeagueRepository.storageKey,
        );

    void expectFileData(LeagueData d) {
      expect(d.match(fromFile.id)!.status, MatchStatus.pendingValidation);
      for (final m in [pending, other]) {
        expect(d.match(m.id)!.status, MatchStatus.pendingReport, reason: m.id);
        expect(d.scoresheet(m.id), isNull, reason: m.id);
      }
      expect(d.pendingValidationCount, 1);
      expect(d.scoresheetsForReview(current).map((m) => m.id), [fromFile.id]);
      expect(
        [
          for (final r in d.standings('primera'))
            (
              r.club.id,
              r.position,
              r.points,
              r.played,
              r.goalsFor,
              r.goalsAgainst,
            ),
        ],
        [
          for (final r in data.standings('primera'))
            (
              r.club.id,
              r.position,
              r.points,
              r.played,
              r.goalsFor,
              r.goalsAgainst,
            ),
        ],
      );
      expect(d.isSuspended(redOf(pending)), isFalse);
      expect(
        d.playerStats('ja-primera-6').goals,
        data.playerStats('ja-primera-6').goals,
      );
    }

    test(
      'deshace envíos y validaciones: la tabla vuelve a la del archivo',
      () async {
        final repo = SampleLeagueRepository(DiskBundle());
        await repo.load();
        await repo.submitScoresheet(sampleSheet(pending));
        await repo.validateScoresheet(pending.id);
        await repo.validateScoresheet(fromFile.id);
        expect(repo.latest.value!.pendingValidationCount, 0);

        final seen = <LeagueData?>[];
        repo.latest.addListener(() => seen.add(repo.latest.value));
        await repo.resetDemo();

        expect(seen, hasLength(1));
        expectFileData(repo.latest.value!);
        expect(await savedValidations(), isNull);
        expect(await savedSheets(), isNull);
        expectFileData(await SampleLeagueRepository(DiskBundle()).load());

        // Se puede volver a validar.
        await repo.validateScoresheet(fromFile.id);
        expect(await savedValidations(), [fromFile.id]);
      },
    );

    test('una validación en curso al reiniciar no reaparece', () async {
      SampleLeagueRepository.overrideSendingTimeForTesting(
        const Duration(milliseconds: 30),
      );
      final repo = SampleLeagueRepository(DiskBundle());
      await repo.load();

      final validating = repo.validateScoresheet(fromFile.id);
      await repo.resetDemo();
      await validating; // terminó (bien) antes de que el reinicio limpiara
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(repo.validatingScoresheets.value, isEmpty);
      expectFileData(repo.latest.value!);
      expect(await savedValidations(), isNull);
      expectFileData(await SampleLeagueRepository(DiskBundle()).load());
    });

    test(
      'una validación que empieza mientras se reinicia tampoco reaparece',
      () async {
        SampleLeagueRepository.overrideSendingTimeForTesting(
          const Duration(milliseconds: 30),
        );
        final repo = SampleLeagueRepository(DiskBundle());
        await repo.load();

        final sending = repo.submitScoresheet(sampleSheet(pending));
        final reset = repo.resetDemo();
        // El reinicio aún espera el envío: llega una validación.
        await Future<void>.delayed(const Duration(milliseconds: 10));
        final validating = repo.validateScoresheet(fromFile.id);
        await Future.wait([sending, validating, reset]);

        expectFileData(repo.latest.value!);
        expect(await savedValidations(), isNull);
        expect(await savedSheets(), isNull);
        expectFileData(await SampleLeagueRepository(DiskBundle()).load());
      },
    );

    test('validar la papeleta recién enviada mientras se reinicia tampoco '
        'reaparece', () async {
      SampleLeagueRepository.overrideSendingTimeForTesting(
        const Duration(milliseconds: 30),
      );
      final repo = SampleLeagueRepository(DiskBundle());
      await repo.load();
      await repo.submitScoresheet(sampleSheet(pending));

      // Validación en curso; el reinicio la espera y luego borra todo.
      final validating = repo.validateScoresheet(pending.id);
      final reset = repo.resetDemo();
      await Future.wait([validating, reset]);

      expectFileData(repo.latest.value!);
      expect(await savedValidations(), isNull);
      expect(await savedSheets(), isNull);
    });

    test(
      'una carga en curso al reiniciar no trae de vuelta lo validado',
      () async {
        SharedPreferences.setMockInitialValues({
          SampleLeagueRepository.validationsKey: [fromFile.id],
        });
        final repo = SampleLeagueRepository(DiskBundle());
        final loading = repo.load();
        await repo.resetDemo();
        await loading;
        expectFileData(repo.latest.value!);
        expect(await savedValidations(), isNull);

        // Lo mismo con el archivo ya leído (p. ej. "Reintentar" justo antes
        // de reiniciar): la carga vieja lee lo guardado antes del reinicio.
        await repo.validateScoresheet(fromFile.id);
        final again = repo.load();
        await repo.resetDemo();
        await again;
        expectFileData(repo.latest.value!);
        expect(await savedValidations(), isNull);

        // Tampoco vuelve con la próxima validación (que guarda lo de memoria).
        await repo.submitScoresheet(sampleSheet(other));
        await repo.validateScoresheet(other.id);
        expect(await savedValidations(), [other.id]);
        final reopened = await SampleLeagueRepository(DiskBundle()).load();
        expect(
          reopened.match(fromFile.id)!.status,
          MatchStatus.pendingValidation,
        );
      },
    );
  });
}
