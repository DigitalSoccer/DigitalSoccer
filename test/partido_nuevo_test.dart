import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/league_repository.dart';
import 'package:anfa_chiguayante/data/match_sheet_store.dart';
import 'package:anfa_chiguayante/data/models/match_sheet.dart';
import 'package:anfa_chiguayante/features/turno/cierre_page.dart';
import 'package:anfa_chiguayante/features/turno/firmas_page.dart';
import 'package:anfa_chiguayante/features/turno/partido_page.dart';
import 'package:anfa_chiguayante/main.dart';
import 'package:anfa_chiguayante/shared/app_bottom_nav.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Etapa 6.5: paso 3 de la nueva papeleta, "Partido", y el "Registro del
/// partido".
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
  final localName = data.club(partido.homeId)!.name;
  final visitaName = data.club(partido.awayId)!.name;

  /// 11 titulares y 1 suplente por lado, todos firmados con camisetas 1 a
  /// 12. [enJuego]: con el partido empezado.
  MatchSheet armada({bool enJuego = true}) {
    var s = MatchSheet(matchId: partido.id);
    for (final (side, squad) in [(Side.home, local), (Side.away, visita)]) {
      for (var i = 0; i < 12; i++) {
        s = s.setRole(
          squad[i].id,
          side,
          i < 11 ? LineupRole.starter : LineupRole.substitute,
          at: at,
        );
        s = s.sign(squad[i].id, shirt: i + 1, strokes: firma, at: at);
      }
    }
    return enJuego ? s.start(at: at) : s;
  }

  group('textos', () {
    test('avisos tras anotar y líneas del registro', () {
      const gol = MatchFact(
        id: 1,
        kind: FactKind.goal,
        side: Side.home,
        playerId: 'x',
      );
      expect(PartidoPage.toast(gol, shirt: 9), 'Gol del N° 9 anotado');
      const amarilla = MatchFact(
        id: 2,
        kind: FactKind.yellow,
        side: Side.home,
        playerId: 'x',
      );
      expect(PartidoPage.toast(amarilla, shirt: 5), 'Amarilla al N° 5');
      expect(
        PartidoPage.toast(amarilla, shirt: 5, secondYellow: true),
        'Segunda amarilla al N° 5: queda expulsado',
      );
      const cambio = MatchFact(
        id: 3,
        kind: FactKind.substitution,
        side: Side.home,
        playerId: 'x',
        playerInId: 'y',
      );
      expect(
        PartidoPage.toast(cambio, shirt: 9, shirtIn: 14),
        'Cambio: sale el N° 9, entra el N° 14',
      );
      const enContra = MatchFact(
        id: 4,
        kind: FactKind.ownGoal,
        side: Side.home,
        playerId: 'x',
      );
      expect(
        PartidoPage.toast(enContra, shirt: 4, rival: 'U.L. Carrera'),
        'Gol en contra del N° 4: suma a U.L. Carrera',
      );
      expect(
        RegistroPage.describe(gol, shirt: 9, name: 'Luis Contreras M.'),
        'Gol · N° 9 Luis Contreras M.',
      );
      expect(RegistroPage.buttonLabel(5, 0), 'Registro del partido (5)');
      expect(
        RegistroPage.buttonLabel(5, 1),
        'Registro del partido (5) · 1 por revisar',
      );
    });
  });

  Future<MatchSheetStore> abrir(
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
    await tester.runAsync(() async {
      await tester.pumpWidget(
        LigaSurApp(repository: SampleLeagueRepository(DiskBundle())),
      );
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
    final boton = find.descendant(
      of: find.byKey(ValueKey('papeleta-${partido.id}')),
      matching: find.byKey(const ValueKey('turno-continuar')),
    );
    await tester.ensureVisible(boton);
    await tester.pumpAndSettle();
    await tester.tap(boton);
    await tester.pumpAndSettle();
    return MatchSheetScope.maybeOf(
      tester.element(find.byType(FirmasPage, skipOffstage: false)),
    )!;
  }

  Future<void> tocar(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Finder numero(String playerId) => find.byKey(ValueKey('numero-$playerId'));
  Finder marcador(String text) => find.descendant(
    of: find.byKey(const ValueKey('partido-marcador')),
    matching: find.text(text),
  );

  Future<void> anotar(
    WidgetTester tester,
    String playerId,
    String accion,
  ) async {
    await tocar(tester, numero(playerId));
    await tocar(tester, find.byKey(ValueKey('accion-$accion')));
  }

  testWidgets('"Siguiente: Partido" empieza el partido y abre Partido', (
    tester,
  ) async {
    final store = await abrir(tester, armada(enJuego: false));
    expect(find.byType(PartidoPage), findsNothing);
    await tocar(tester, find.byKey(const ValueKey('paso-siguiente')));
    expect(find.byType(PartidoPage), findsOneWidget);
    expect(store.sheetOf(partido.id)!.status, SheetStatus.inPlay);
    expect(marcador('0 – 0'), findsOneWidget);
    expect(find.text(PartidoPage.hint), findsOneWidget);
    // Los 11 en cancha del local; el suplente no.
    expect(numero(local[0].id), findsOneWidget);
    expect(numero(local[11].id), findsNothing);
  });

  testWidgets('con el partido en juego, Continuar abre Partido', (
    tester,
  ) async {
    await abrir(tester, armada());
    expect(find.byType(PartidoPage), findsOneWidget);
  });

  testWidgets('gol: suma al marcador, avisa y Deshacer lo quita', (
    tester,
  ) async {
    final store = await abrir(tester, armada());
    await tocar(tester, numero(local[8].id));
    expect(find.text('N° 9 · ${local[8].name}'), findsOneWidget);
    await tocar(tester, find.byKey(const ValueKey('accion-gol')));
    expect(marcador('1 – 0'), findsOneWidget);
    expect(find.text('Gol del N° 9 anotado'), findsOneWidget);
    expect(
      find.descendant(of: numero(local[8].id), matching: find.text('+1')),
      findsOneWidget,
    );
    expect(store.sheetOf(partido.id)!.goalsOf(local[8].id), 1);

    await tocar(tester, find.byKey(const ValueKey('partido-deshacer')));
    expect(marcador('0 – 0'), findsOneWidget);
    expect(store.sheetOf(partido.id)!.facts, isEmpty);
  });

  testWidgets('segunda amarilla: avisa la expulsión y sale de los números', (
    tester,
  ) async {
    await abrir(tester, armada());
    await anotar(tester, local[4].id, 'amarilla');
    expect(find.text('Amarilla al N° 5'), findsOneWidget);
    await anotar(tester, local[4].id, 'amarilla');
    expect(
      find.text('Segunda amarilla al N° 5: queda expulsado'),
      findsOneWidget,
    );
    expect(numero(local[4].id), findsNothing);
  });

  testWidgets('roja: sale de los números', (tester) async {
    await abrir(tester, armada());
    await anotar(tester, local[2].id, 'roja');
    expect(find.text('Roja al N° 3'), findsOneWidget);
    expect(numero(local[2].id), findsNothing);
  });

  testWidgets('cambio: elige quién entra entre los suplentes que firmaron', (
    tester,
  ) async {
    final store = await abrir(tester, armada());
    await anotar(tester, local[8].id, 'cambio');
    expect(find.text(PartidoPage.whoInLabel), findsOneWidget);
    await tocar(tester, find.byKey(ValueKey('entra-${local[11].id}')));
    expect(find.text('Cambio: sale el N° 9, entra el N° 12'), findsOneWidget);
    expect(numero(local[8].id), findsNothing);
    expect(numero(local[11].id), findsOneWidget);
    expect(store.sheetOf(partido.id)!.onField, contains(local[11].id));
  });

  testWidgets('sin suplentes firmados, el cambio lo avisa', (tester) async {
    final s = armada().voidSignature(local[11].id, at: at);
    await abrir(tester, s);
    await anotar(tester, local[8].id, 'cambio');
    expect(find.byKey(const ValueKey('partido-sin-suplentes')), findsOneWidget);
    await tocar(tester, find.byKey(const ValueKey('cambio-cancelar')));
    expect(find.byKey(const ValueKey('accion-gol')), findsOneWidget);
  });

  testWidgets('gol en contra suma al rival; gol sin jugador al equipo', (
    tester,
  ) async {
    final store = await abrir(tester, armada());
    await anotar(tester, local[3].id, 'gol-en-contra');
    expect(marcador('0 – 1'), findsOneWidget);
    expect(
      find.text('Gol en contra del N° 4: suma a $visitaName'),
      findsOneWidget,
    );
    // Otro toque al número cierra el aviso; queda la indicación.
    await tocar(tester, numero(local[0].id));
    await tocar(tester, numero(local[0].id));
    await tocar(tester, find.byKey(const ValueKey('accion-gol-sin-jugador')));
    expect(marcador('1 – 1'), findsOneWidget);
    expect(store.sheetOf(partido.id)!.goalsOf(local[3].id), 0);
  });

  testWidgets('la pestaña del visitante anota para el visitante', (
    tester,
  ) async {
    await abrir(tester, armada());
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('partido-equipos')),
        matching: find.text(visitaName),
      ),
    );
    await tester.pumpAndSettle();
    expect(numero(local[0].id), findsNothing);
    await anotar(tester, visita[9].id, 'gol');
    expect(marcador('0 – 1'), findsOneWidget);
    expect(find.text(localName), findsWidgets);
  });

  testWidgets('Registro: cambiar el jugador de un gol y quitarlo', (
    tester,
  ) async {
    final store = await abrir(tester, armada());
    await anotar(tester, local[8].id, 'gol');
    await tocar(tester, find.byKey(const ValueKey('partido-registro')));
    expect(find.byType(RegistroPage), findsOneWidget);
    final id = store.sheetOf(partido.id)!.facts.single.id;
    await tocar(tester, find.byKey(ValueKey('hecho-$id')));
    await tocar(tester, find.byKey(const ValueKey('registro-cambiar')));
    await tocar(tester, find.byKey(ValueKey('cambiar-a-${local[9].id}')));
    var sheet = store.sheetOf(partido.id)!;
    expect(sheet.goalsOf(local[8].id), 0);
    expect(sheet.goalsOf(local[9].id), 1);
    expect(sheet.score.home, 1);
    expect(find.text('Gol · N° 10 ${local[9].name}'), findsOneWidget);

    await tocar(tester, find.byKey(ValueKey('hecho-$id')));
    await tocar(tester, find.byKey(const ValueKey('registro-quitar')));
    sheet = store.sheetOf(partido.id)!;
    expect(sheet.facts, isEmpty);
    expect(find.text(RegistroPage.empty), findsOneWidget);
    expect(sheet.history.last.text, contains('Quitó'));

    // Volver: el marcador se corrigió solo.
    await tester.tap(find.bySemanticsLabel('Volver a Partido'));
    await tester.pumpAndSettle();
    expect(marcador('0 – 0'), findsOneWidget);
  });

  testWidgets('Registro: un hecho de quien entró en un cambio quitado se '
      'marca para revisar', (tester) async {
    var s = armada();
    s = s.addFact(
      FactKind.substitution,
      Side.home,
      playerId: local[8].id,
      playerInId: local[11].id,
      at: at,
    );
    s = s.addFact(FactKind.goal, Side.home, playerId: local[11].id, at: at);
    s = s.removeFact(s.facts.first.id, at: at);
    await abrir(tester, s);
    expect(find.text(RegistroPage.buttonLabel(1, 1)), findsOneWidget);
    await tocar(tester, find.byKey(const ValueKey('partido-registro')));
    expect(find.text(RegistroPage.reviewLabel), findsOneWidget);
  });

  testWidgets('"Terminó el partido" cierra el partido y abre Cierre', (
    tester,
  ) async {
    final store = await abrir(tester, armada());
    await tocar(tester, find.byKey(const ValueKey('paso-siguiente')));
    expect(find.byType(CierrePage), findsOneWidget);
    expect(store.sheetOf(partido.id)!.status, SheetStatus.closed);
  });

  for (final size in const [Size(320, 568), Size(1280, 800)]) {
    testWidgets('sin desbordes a ${size.width.toInt()} px', (tester) async {
      await abrir(tester, armada(), size: size);
      await anotar(tester, local[4].id, 'amarilla');
      await anotar(tester, local[8].id, 'gol');
      await tocar(tester, numero(local[8].id));
      await tocar(tester, find.byKey(const ValueKey('accion-cambio')));
      await tocar(tester, find.byKey(const ValueKey('partido-registro')));
      expect(tester.takeException(), isNull);
    });
  }
}
