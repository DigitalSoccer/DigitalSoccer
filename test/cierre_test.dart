import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/league_repository.dart';
import 'package:anfa_chiguayante/data/match_sheet_store.dart';
import 'package:anfa_chiguayante/data/models/match_sheet.dart';
import 'package:anfa_chiguayante/features/turno/cierre_page.dart';
import 'package:anfa_chiguayante/features/turno/firmar_page.dart';
import 'package:anfa_chiguayante/features/turno/partido_page.dart';
import 'package:anfa_chiguayante/features/turno/turno_page.dart';
import 'package:anfa_chiguayante/main.dart';
import 'package:anfa_chiguayante/shared/app_bottom_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Etapa 6.6: paso 4 de la nueva papeleta, "Cierre y envío".
void main() {
  final data = LeagueData.fromJson(
    jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  final at = DateTime(2026, 12, 5, 15, 38);
  const firma = [
    [
      100,
      500,
      200,
      400,
      300,
      600,
      400,
      300,
      500,
      650,
      600,
      350,
      700,
      500,
      800,
      450,
    ],
  ];
  final partido = data
      .matchesOf(round: data.currentRound, serieId: 'primera')
      .where((m) => m.status == MatchStatus.pendingReport)
      .first;
  final local = data.squad(partido.homeId, partido.serieId);
  final visita = data.squad(partido.awayId, partido.serieId);
  final nombres = {for (final p in data.players) p.id: p.name};

  /// 11 titulares y 1 suplente por lado (camisetas 1 a 12), en juego, con
  /// dos goles del 9 local, uno del 10 visita y una amarilla. [firmados]:
  /// cuántos firmaron (todos por defecto). [estado]: cerrada, enviada…
  MatchSheet armada({int firmados = 24, SheetStatus? estado}) {
    var s = MatchSheet(matchId: partido.id);
    var n = 0;
    for (final (side, squad) in [(Side.home, local), (Side.away, visita)]) {
      for (var i = 0; i < 12; i++) {
        s = s.setRole(
          squad[i].id,
          side,
          i < 11 ? LineupRole.starter : LineupRole.substitute,
          at: at,
        );
        if (n++ < firmados) {
          s = s.sign(squad[i].id, shirt: i + 1, strokes: firma, at: at);
        }
      }
    }
    s = s.start(at: at);
    s = s.addFact(FactKind.goal, Side.home, playerId: local[8].id, at: at);
    s = s.addFact(FactKind.goal, Side.home, playerId: local[8].id, at: at);
    s = s.addFact(FactKind.goal, Side.away, playerId: visita[9].id, at: at);
    s = s.addFact(FactKind.yellow, Side.home, playerId: local[4].id, at: at);
    if (estado == SheetStatus.closed || estado == SheetStatus.sent) {
      s = s.close(at: at);
    }
    if (estado == SheetStatus.sent) s = s.markSent(at: at);
    return s;
  }

  group('textos', () {
    test('resumen, aviso de lo que falta y quién firma', () {
      expect(CierrePage.goalsLine(const []), 'Goles: no hubo');
      expect(
        CierrePage.goalsLine(const ['N° 9 Fuentes (2)', 'N° 10 Mora']),
        'Goles: N° 9 Fuentes (2) · N° 10 Mora',
      );
      expect(CierrePage.cardsLine(2, 0), 'Tarjetas: 2 amarillas, sin rojas');
      expect(CierrePage.cardsLine(1, 1), 'Tarjetas: 1 amarilla, 1 roja');
      expect(CierrePage.cardsLine(0, 0), 'Tarjetas: no hubo');
      expect(CierrePage.signedLine(22, 22), 'Firmaron: 22 de 22 jugadores');
      expect(CierrePage.missingNotice(0, const []), isNull);
      expect(
        CierrePage.missingNotice(0, const [ClosingSigner.referee]),
        'Falta la firma del árbitro. Puedes enviar igual.',
      );
      expect(
        CierrePage.missingNotice(2, ClosingSigner.values),
        'Faltan 2 firmas de jugadores, la firma del turno y la firma del '
        'árbitro. Puedes enviar igual.',
      );
      expect(
        CierrePage.missingNotice(1, const []),
        'Falta 1 firma de jugador. Puedes enviar igual.',
      );
      expect(
        CierrePage.signerName(ClosingSigner.turno, 'El Tigre'),
        'Turno · El Tigre',
      );
      expect(CierrePage.signerName(ClosingSigner.referee, 'X'), 'Árbitro');
      expect(
        PapelPage.row(
          shirt: 9,
          name: 'Rodrigo Ortiz R.',
          role: LineupRole.starter,
          goals: 2,
          yellows: 1,
        ),
        '9 · Rodrigo Ortiz R. · T · 2 goles · amarilla',
      );
    });
  });

  group('modelo', () {
    test('firmas de cierre: solo con el partido cerrado; se anulan y se '
        'guardan', () {
      final enJuego = armada();
      expect(
        () => enJuego.signClosing(ClosingSigner.turno, strokes: firma, at: at),
        throwsA(isA<ScoresheetRejected>()),
      );
      final cerrada = armada(estado: SheetStatus.closed);
      expect(
        () => cerrada.signClosing(
          ClosingSigner.turno,
          strokes: const [
            [1, 1],
          ],
          at: at,
        ),
        throwsA(
          isA<ScoresheetRejected>().having(
            (e) => e.message,
            'mensaje',
            'Falta la firma.',
          ),
        ),
      );
      final firmada = cerrada.signClosing(
        ClosingSigner.referee,
        strokes: firma,
        at: at,
      );
      expect(firmada.closingSignatures.keys, [ClosingSigner.referee]);
      final copia = MatchSheet.fromJson(
        jsonDecode(jsonEncode(firmada.toJson())) as Map<String, dynamic>,
      );
      expect(copia.closingSignatures[ClosingSigner.referee]!.strokes, firma);
      expect(
        firmada.clearClosing(ClosingSigner.referee, at: at).closingSignatures,
        isEmpty,
      );
      // Con el informe se mantienen.
      expect(
        firmada.withReport('Sin novedades.').closingSignatures,
        hasLength(1),
      );
    });
  });

  Future<(MatchSheetStore, SampleLeagueRepository)> abrir(
    WidgetTester tester,
    MatchSheet guardada, {
    Size size = const Size(390, 844),
  }) async {
    phone(tester, size);
    SharedPreferences.setMockInitialValues({
      'session_kind': 'account',
      'session_rut': testAccount('turno')['rut'] as String,
      MatchSheetStore.storageKey: jsonEncode({
        guardada.matchId: guardada.toJson(),
      }),
    });
    final repo = SampleLeagueRepository(DiskBundle());
    await tester.runAsync(() async {
      await tester.pumpWidget(LigaSurApp(repository: repo));
      await waitForApp(tester);
    });
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AppBottomNav),
        matching: find.text('Más'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Panel del turno'));
    await tester.pumpAndSettle();
    final chip = find.descendant(
      of: find.byKey(const ValueKey('turno-series')),
      matching: find.text('Primera'),
    );
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    final store = MatchSheetScope.maybeOf(
      tester.element(find.byType(TurnoPage)),
    )!;
    if (guardada.status.editable) {
      final boton = find.descendant(
        of: find.byKey(ValueKey('papeleta-${partido.id}')),
        matching: find.byKey(const ValueKey('turno-continuar')),
      );
      await tester.ensureVisible(boton);
      await tester.pumpAndSettle();
      await tester.tap(boton);
      await tester.pumpAndSettle();
    }
    return (store, repo);
  }

  Future<void> tocar(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Finder porKey(String key) => find.byKey(ValueKey(key));

  testWidgets('"Terminó el partido" abre Cierre con el resumen', (
    tester,
  ) async {
    final (store, _) = await abrir(tester, armada(firmados: 22));
    expect(find.byType(PartidoPage), findsOneWidget);
    await tocar(tester, porKey('paso-siguiente'));
    expect(find.byType(CierrePage), findsOneWidget);
    expect(store.sheetOf(partido.id)!.status, SheetStatus.closed);
    expect(find.text(CierrePage.title), findsOneWidget);
    expect(
      find.descendant(
        of: porKey('cierre-marcador'),
        matching: find.text('2 – 1'),
      ),
      findsOneWidget,
    );
    final resumen = tester.widget<Text>(porKey('cierre-resumen')).data!;
    expect(resumen, contains('Goles: N° 9 ${nombres[local[8].id]} (2)'));
    expect(resumen, contains('N° 10 ${nombres[visita[9].id]}'));
    expect(resumen, contains('Tarjetas: 1 amarilla, sin rojas'));
    expect(resumen, contains('Firmaron: 22 de 24 jugadores'));
    expect(
      find.text(
        'Faltan 2 firmas de jugadores, la firma del turno y la firma del '
        'árbitro. Puedes enviar igual.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('"‹ Partido" vuelve al partido para corregir', (tester) async {
    final (store, _) = await abrir(tester, armada(estado: SheetStatus.closed));
    // "Continuar" con la papeleta cerrada abre Cierre.
    expect(find.byType(CierrePage), findsOneWidget);
    await tocar(tester, find.bySemanticsLabel('Volver a Partido'));
    expect(find.byType(CierrePage), findsNothing);
    expect(find.byType(PartidoPage), findsOneWidget);
    expect(store.sheetOf(partido.id)!.status, SheetStatus.inPlay);
    // Corrige y vuelve: el resumen se actualiza.
    await tocar(tester, porKey('partido-registro'));
    await tocar(tester, porKey('hecho-3'));
    await tocar(tester, porKey('registro-quitar'));
    await tocar(tester, find.bySemanticsLabel('Volver a Partido'));
    await tocar(tester, porKey('paso-siguiente'));
    expect(
      find.descendant(
        of: porKey('cierre-marcador'),
        matching: find.text('2 – 0'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('el informe se guarda al escribir', (tester) async {
    final (store, _) = await abrir(tester, armada(estado: SheetStatus.closed));
    await tester.enterText(porKey('cierre-informe'), 'Sin novedades.');
    await tester.pump();
    expect(store.sheetOf(partido.id)!.report, 'Sin novedades.');
  });

  testWidgets('el turno firma el cierre y puede anular su firma', (
    tester,
  ) async {
    final (store, _) = await abrir(tester, armada(estado: SheetStatus.closed));
    await tocar(
      tester,
      find.descendant(
        of: porKey('cierre-firma-turno'),
        matching: porKey('cierre-firmar'),
      ),
    );
    expect(find.byType(FirmarPage), findsOneWidget);
    expect(find.text(FirmarPage.closingEyebrow), findsOneWidget);
    expect(porKey('firmar-camiseta'), findsNothing);
    final pad = porKey('firmar-recuadro');
    await tester.ensureVisible(pad);
    await tester.pumpAndSettle();
    final g = await tester.startGesture(
      tester.getTopLeft(pad) + const Offset(30, 60),
    );
    for (var i = 0; i < 10; i++) {
      await g.moveBy(Offset(20, i.isEven ? -25 : 25));
    }
    await g.up();
    await tester.pump();
    await tocar(tester, porKey('firmar-listo'));
    expect(find.byType(FirmarPage), findsNothing);
    expect(store.sheetOf(partido.id)!.closingSignatures.keys, [
      ClosingSigner.turno,
    ]);
    expect(
      find.descendant(
        of: porKey('cierre-firma-turno'),
        matching: find.textContaining('Firmó'),
      ),
      findsOneWidget,
    );
    await tocar(tester, porKey('cierre-firma-turno'));
    await tocar(tester, porKey('cierre-anular'));
    expect(store.sheetOf(partido.id)!.closingSignatures, isEmpty);
    expect(
      find.descendant(
        of: porKey('cierre-firma-turno'),
        matching: find.text(CierrePage.pendingSign),
      ),
      findsOneWidget,
    );
  });

  testWidgets('enviar pide confirmar; "Revisar" no envía; "Sí, enviar" '
      'envía una vez y queda en solo lectura', (tester) async {
    final (store, repo) = await abrir(
      tester,
      armada(estado: SheetStatus.closed),
    );
    await tester.enterText(porKey('cierre-informe'), 'Sin novedades.');
    await tester.pump();
    await tocar(tester, porKey('cierre-enviar'));
    expect(find.text(CierrePage.question), findsOneWidget);
    await tocar(tester, porKey('cierre-revisar'));
    expect(find.text(CierrePage.question), findsNothing);
    expect(store.sheetOf(partido.id)!.status, SheetStatus.closed);

    await tocar(tester, porKey('cierre-enviar'));
    await tester.tap(porKey('cierre-si-enviar'));
    await tester.pump();
    expect(store.sheetOf(partido.id)!.status, SheetStatus.sent);
    expect(find.text(CierrePage.sendingTitle), findsOneWidget);
    await tester.pump(SampleLeagueRepository.sendingTime);
    await tester.pumpAndSettle();
    expect(find.text(CierrePage.sentTitle), findsOneWidget);
    final latest = repo.latest.value!;
    expect(latest.match(partido.id)!.status, MatchStatus.pendingValidation);
    final enviada = latest.scoresheet(partido.id)!;
    expect((enviada.homeGoals, enviada.awayGoals), (2, 1));
    expect(enviada.report, 'Sin novedades.');
    expect(enviada.lineOf(local[8].id)!.goals, 2);
    expect(enviada.lineOf(local[4].id)!.yellow, isTrue);
    // Solo lectura: sin informe editable ni botones de firma.
    expect(tester.widget<TextField>(porKey('cierre-informe')).enabled, isFalse);
    expect(porKey('cierre-firmar'), findsNothing);
    // "Volver" lleva a la lista; el partido ya no está pendiente.
    await tocar(tester, porKey('cierre-volver'));
    expect(find.byType(CierrePage), findsNothing);
    expect(find.byType(TurnoPage), findsOneWidget);
  });

  testWidgets('una papeleta guardada sin señal se manda sola al abrir '
      'Partidos de la fecha', (tester) async {
    final (_, repo) = await abrir(tester, armada(estado: SheetStatus.sent));
    await tester.pump(SampleLeagueRepository.sendingTime);
    await tester.pumpAndSettle();
    expect(
      repo.latest.value!.match(partido.id)!.status,
      MatchStatus.pendingValidation,
    );
    expect(find.text('Se enviará cuando haya señal'), findsNothing);
  });

  testWidgets('"Ver como papel" muestra la papeleta como hoja', (tester) async {
    await abrir(tester, armada(estado: SheetStatus.closed));
    await tocar(tester, porKey('cierre-papel'));
    expect(find.byType(PapelPage), findsOneWidget);
    expect(find.text(PapelPage.eyebrow), findsOneWidget);
    expect(
      find.text(
        PapelPage.row(
          shirt: 9,
          name: nombres[local[8].id]!,
          role: LineupRole.starter,
          goals: 2,
        ),
      ),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text(PapelPage.note),
      300,
      scrollable: find.descendant(
        of: porKey('papel-lista'),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text(PapelPage.note), findsOneWidget);
    await tocar(tester, find.bySemanticsLabel('Volver a Cierre'));
    expect(find.byType(CierrePage), findsOneWidget);
  });

  for (final size in const [Size(320, 568), Size(1280, 800)]) {
    testWidgets('sin desbordes a ${size.width.toInt()} px', (tester) async {
      await abrir(tester, armada(estado: SheetStatus.closed), size: size);
      expect(tester.takeException(), isNull);
      await tocar(tester, porKey('cierre-enviar'));
      expect(tester.takeException(), isNull);
      await tocar(tester, porKey('cierre-papel'));
      expect(tester.takeException(), isNull);
    });
  }
}
