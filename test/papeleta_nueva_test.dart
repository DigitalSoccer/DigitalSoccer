import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/match_sheet_store.dart';
import 'package:anfa_chiguayante/data/models/match_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Etapa 6.1: base de la nueva papeleta del turno (modelo `MatchSheet` y
/// guardado en el teléfono con `MatchSheetStore`).
void main() {
  final at = DateTime(2026, 12, 5, 15, 30);
  const firma = [
    [100, 500, 200, 400, 300, 600, 400, 300, 500, 650, 600, 350, 700, 500, 800, 450],
  ];

  /// Papeleta con [n] titulares y [subs] suplentes por lado, todos firmados
  /// (camisetas 1, 2, 3…), y el partido empezado si [started].
  MatchSheet armada({int n = 11, int subs = 3, bool started = true}) {
    var s = MatchSheet(matchId: 'm1');
    for (final side in Side.values) {
      for (var i = 1; i <= n + subs; i++) {
        final id = '${side.code}$i';
        s = s.setRole(id, side, i <= n ? LineupRole.starter : LineupRole.substitute, at: at);
        s = s.sign(id, shirt: i, strokes: firma, at: at);
      }
    }
    return started ? s.start(at: at) : s;
  }

  group('Titulares y suplentes', () {
    test('no deja un titular 12', () {
      final s = armada(started: false);
      expect(
        () => s.setRole('local99', Side.home, LineupRole.starter, at: at),
        throwsA(isA<ScoresheetRejected>().having((e) => e.message, 'mensaje',
            'Ya hay 11 titulares. Pasa uno a suplente primero.')),
      );
      // Como suplente sí.
      expect(
        s.setRole('local99', Side.home, LineupRole.substitute, at: at)
            .lineupOf(Side.home, LineupRole.substitute)
            .length,
        4,
      );
    });

    test('no saca a un jugador que ya firmó', () {
      final s = armada(started: false);
      expect(() => s.setRole('local1', Side.home, null, at: at),
          throwsA(isA<ScoresheetRejected>()));
      final sinFirma = s.voidSignature('local1', at: at);
      expect(sinFirma.setRole('local1', Side.home, null, at: at).entryOf('local1'),
          isNull);
    });

    test('después del pitazo solo entra un suplente nuevo', () {
      final s = armada();
      expect(() => s.setRole('local1', Side.home, LineupRole.substitute, at: at),
          throwsA(isA<ScoresheetRejected>()));
      final conAtrasado =
          s.setRole('local50', Side.home, LineupRole.substitute, at: at);
      expect(conAtrasado.entryOf('local50')?.role, LineupRole.substitute);
    });
  });

  group('Firmas', () {
    test('número repetido, sin trazo y firmar dos veces se rechazan', () {
      var s = MatchSheet(matchId: 'm1')
          .setRole('a', Side.home, LineupRole.starter, at: at)
          .setRole('b', Side.home, LineupRole.starter, at: at)
          .setRole('c', Side.away, LineupRole.starter, at: at);
      s = s.sign('a', shirt: 10, strokes: firma, at: at);
      expect(() => s.sign('b', shirt: 10, strokes: firma, at: at),
          throwsA(isA<ScoresheetRejected>()));
      // El mismo número en el otro equipo sí.
      expect(s.sign('c', shirt: 10, strokes: firma, at: at).entryOf('c')!.shirt, 10);
      expect(
        () => s.sign('b', shirt: 7, strokes: const [[1, 1]], at: at),
        throwsA(isA<ScoresheetRejected>()
            .having((e) => e.message, 'mensaje', 'Falta la firma.')),
      );
      expect(() => s.sign('a', shirt: 10, strokes: firma, at: at),
          throwsA(isA<ScoresheetRejected>()));
    });

    test('anular la firma deja firmar de nuevo y queda en el historial', () {
      var s = MatchSheet(matchId: 'm1')
          .setRole('a', Side.home, LineupRole.starter, at: at)
          .sign('a', shirt: 9, strokes: firma, at: at)
          .voidSignature('a', at: at);
      expect(s.entryOf('a')!.signed, isFalse);
      s = s.sign('a', shirt: 9, strokes: firma, at: at);
      expect(s.entryOf('a')!.signed, isTrue);
      expect(s.history.map((h) => h.text), contains('Anuló la firma de a.'));
    });

    test('el que firma con el partido empezado queda atrasado', () {
      final s = armada()
          .setRole('local50', Side.home, LineupRole.substitute, at: at)
          .sign('local50', shirt: 50, strokes: firma, at: at);
      expect(s.entryOf('local50')!.signature!.late, isTrue);
      expect(s.entryOf('local1')!.signature!.late, isFalse);
    });
  });

  group('Partido', () {
    test('el marcador sale de los goles, también en contra y sin identificar', () {
      final s = armada()
          .addFact(FactKind.goal, Side.home, playerId: 'local9', at: at)
          .addFact(FactKind.ownGoal, Side.home, playerId: 'local4', at: at)
          .addFact(FactKind.unknownGoal, Side.away, at: at);
      expect(s.score, (home: 1, away: 2));
      expect(s.goalsOf('local4'), 0);
    });

    test('gol al jugador equivocado: se cambia de jugador sin tocar el marcador', () {
      var s = armada().addFact(FactKind.goal, Side.home, playerId: 'local9', at: at);
      final id = s.facts.single.id;
      s = s.changeFactPlayer(id, 'local10', at: at);
      expect(s.goalsOf('local9'), 0);
      expect(s.goalsOf('local10'), 1);
      expect(s.score, (home: 1, away: 0));
      expect(s.history.last.text, contains('Corrigió gol'));
    });

    test('gol anotado por error: se quita y el marcador se corrige', () {
      var s = armada()
          .addFact(FactKind.goal, Side.home, playerId: 'local9', at: at)
          .addFact(FactKind.goal, Side.away, playerId: 'visita7', at: at);
      s = s.removeFact(s.facts.first.id, at: at);
      expect(s.score, (home: 0, away: 1));
      s = s.undoLastFact(at: at);
      expect(s.score, (home: 0, away: 0));
      expect(s.facts, isEmpty);
    });

    test('gol sin identificar se asigna después', () {
      var s = armada().addFact(FactKind.unknownGoal, Side.home, at: at);
      s = s.changeFactPlayer(s.facts.single.id, 'local8', at: at);
      expect(s.facts.single.kind, FactKind.goal);
      expect(s.goalsOf('local8'), 1);
    });

    test('segunda amarilla expulsa, y quitarla lo devuelve a la cancha', () {
      var s = armada()
          .addFact(FactKind.yellow, Side.home, playerId: 'local5', at: at)
          .addFact(FactKind.yellow, Side.home, playerId: 'local5', at: at);
      expect(s.sentOff('local5'), isTrue);
      expect(s.onField.contains('local5'), isFalse);
      expect(() => s.addFact(FactKind.goal, Side.home, playerId: 'local5', at: at),
          throwsA(isA<ScoresheetRejected>().having(
              (e) => e.message, 'mensaje', 'Ese jugador fue expulsado.')));
      s = s.undoLastFact(at: at);
      expect(s.sentOff('local5'), isFalse);
      expect(s.toScoresheet().lineOf('local5')!.red, isFalse);
    });

    test('cambios: solo suplentes firmados que no hayan entrado', () {
      var s = armada();
      expect(
          () => s.addFact(FactKind.substitution, Side.home,
              playerId: 'local9', playerInId: 'local2', at: at),
          throwsA(isA<ScoresheetRejected>()));
      s = s.addFact(FactKind.substitution, Side.home,
          playerId: 'local9', playerInId: 'local12', at: at);
      expect(s.onField.contains('local12'), isTrue);
      expect(s.onField.contains('local9'), isFalse);
      expect(
          () => s.addFact(FactKind.substitution, Side.home,
              playerId: 'local8', playerInId: 'local12', at: at),
          throwsA(isA<ScoresheetRejected>()));
    });

    test('quitar un cambio marca para revisar los hechos de quien entró', () {
      var s = armada()
          .addFact(FactKind.substitution, Side.home,
              playerId: 'local9', playerInId: 'local12', at: at)
          .addFact(FactKind.goal, Side.home, playerId: 'local12', at: at);
      final cambio = s.facts.first.id;
      final gol = s.facts.last.id;
      expect(s.factsToReview, isEmpty);
      s = s.removeFact(cambio, at: at);
      expect(s.factsToReview, {gol});
    });

    test('sin partido empezado no se anotan hechos; enviada no se edita', () {
      final antes = armada(started: false);
      expect(() => antes.addFact(FactKind.unknownGoal, Side.home, at: at),
          throwsA(isA<ScoresheetRejected>()));
      final enviada = armada()
          .addFact(FactKind.goal, Side.home, playerId: 'local9', at: at)
          .close(at: at)
          .markSent(at: at);
      expect(enviada.status, SheetStatus.sent);
      expect(() => enviada.removeFact(enviada.facts.single.id, at: at),
          throwsA(isA<ScoresheetRejected>()));
    });
  });

  group('Envío y guardado', () {
    test('toScoresheet pasa la validación de la etapa 4 con datos reales', () {
      final json = jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
          as Map<String, dynamic>;
      final data = LeagueData.fromJson(json);
      final match = data.matches.firstWhere((m) =>
          m.status == MatchStatus.pendingReport && m.round == data.currentRound);
      final home = data.squad(match.homeId, match.serieId);
      final away = data.squad(match.awayId, match.serieId);
      var s = MatchSheet(matchId: match.id);
      for (final (side, squad) in [(Side.home, home), (Side.away, away)]) {
        for (var i = 0; i < squad.length && i < 14; i++) {
          s = s
              .setRole(squad[i].id, side,
                  i < 11 ? LineupRole.starter : LineupRole.substitute, at: at)
              .sign(squad[i].id, shirt: i + 1, strokes: firma, at: at);
        }
      }
      s = s
          .start(at: at)
          .addFact(FactKind.goal, Side.home, playerId: home[8].id, at: at)
          .addFact(FactKind.substitution, Side.away,
              playerId: away[3].id, playerInId: away[11].id, at: at)
          .addFact(FactKind.goal, Side.away, playerId: away[11].id, at: at)
          .addFact(FactKind.yellow, Side.away, playerId: away[2].id, at: at);
      final sheet = s.toScoresheet();
      expect(() => data.checkScoresheet(sheet), returnsNormally);
      expect(data.scoresheetGoalWarnings(sheet), isEmpty);
      expect((sheet.homeGoals, sheet.awayGoals), (1, 1));
      expect(sheet.lineOf(away[11].id)!.present, isTrue);
      expect(sheet.lineOf(away[12].id)!.present, isFalse);
    });

    test('se guarda en el teléfono y se recupera al abrir la app de nuevo', () async {
      SharedPreferences.setMockInitialValues({});
      final sheet = armada()
          .addFact(FactKind.goal, Side.home, playerId: 'local9', at: at)
          .withReport('Sin incidentes.');
      expect(await MatchSheetStore().save(sheet), isTrue);

      // "Se cierra la app": un almacén nuevo lee lo guardado.
      final reabierta = (await MatchSheetStore().load())['m1']!;
      expect(jsonEncode(reabierta.toJson()), jsonEncode(sheet.toJson()));
      expect(reabierta.score, (home: 1, away: 0));
      expect(reabierta.entryOf('local1')!.signature!.isEnough, isTrue);

      final store = MatchSheetStore();
      await store.load();
      await store.remove('m1');
      expect(await MatchSheetStore().load(), isEmpty);
    });

    test('una papeleta guardada ilegible se descarta sin perder las demás', () async {
      SharedPreferences.setMockInitialValues({
        MatchSheetStore.storageKey: jsonEncode({
          'm1': armada().toJson(),
          'm2': {'roto': true},
        }),
      });
      final sheets = await MatchSheetStore().load();
      expect(sheets.keys, ['m1']);
    });
  });
}
