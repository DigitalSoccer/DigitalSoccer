import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/league_repository.dart';
import 'package:anfa_chiguayante/data/match_sheet_store.dart';
import 'package:anfa_chiguayante/data/models/match_sheet.dart';
import 'package:anfa_chiguayante/features/papeleta/papeleta_page.dart';
import 'package:anfa_chiguayante/features/turno/firmas_page.dart';
import 'package:anfa_chiguayante/features/turno/turno_page.dart';
import 'package:anfa_chiguayante/main.dart';
import 'package:anfa_chiguayante/shared/app_bottom_nav.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Etapa 6.2: Partidos de la fecha con el paso de cada papeleta nueva, el
/// botón "Empezar papeleta" / "Continuar" y el aviso "Lista para usar sin
/// señal".
void main() {
  final data = LeagueData.fromJson(
      jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
          as Map<String, dynamic>);
  final at = DateTime(2026, 12, 5, 15);
  const firma = [
    [100, 500, 200, 400, 300, 600, 400, 300, 500, 650, 600, 350, 700, 500, 800, 450],
  ];
  final pendientes = data
      .matchesOf(round: data.currentRound, serieId: 'primera')
      .where((m) => m.status == MatchStatus.pendingReport)
      .toList();
  final enCurso = pendientes.first;

  /// Papeleta de [m] con 11 titulares por lado y [firmados] firmas.
  MatchSheet armada(Match m, {int firmados = 0}) {
    var s = MatchSheet(matchId: m.id);
    var n = 0;
    for (final (side, clubId) in [(Side.home, m.homeId), (Side.away, m.awayId)]) {
      final squad = data.squad(clubId, m.serieId);
      for (var i = 0; i < 11; i++) {
        s = s.setRole(squad[i].id, side, LineupRole.starter, at: at);
        if (n++ < firmados) {
          s = s.sign(squad[i].id, shirt: i + 1, strokes: firma, at: at);
        }
      }
    }
    return s;
  }

  group('stepLabel', () {
    test('cada estado en palabras', () {
      expect(TurnoPage.stepLabel(null), 'Sin empezar');
      expect(TurnoPage.stepLabel(MatchSheet(matchId: 'x')),
          'Paso 1 de 4: faltan titulares');
      expect(TurnoPage.stepLabel(armada(enCurso, firmados: 18)),
          'Paso 2 de 4: faltan 4 firmas');
      expect(TurnoPage.stepLabel(armada(enCurso, firmados: 21)),
          'Paso 2 de 4: falta 1 firma');
      final listas = armada(enCurso, firmados: 22);
      expect(TurnoPage.stepLabel(listas), 'Paso 2 de 4: firmas listas');
      final enJuego = listas.start(at: at);
      expect(TurnoPage.stepLabel(enJuego), 'Paso 3 de 4: partido en juego');
      expect(TurnoPage.stepLabel(enJuego.close(at: at)),
          'Paso 4 de 4: falta enviar');
    });
  });

  test('el almacén avisa cuando cambia una papeleta', () async {
    SharedPreferences.setMockInitialValues({});
    final store = MatchSheetStore();
    var avisos = 0;
    store.addListener(() => avisos++);
    await store.save(armada(enCurso));
    await store.remove(enCurso.id);
    await store.clear();
    expect(avisos, 3);
    store.dispose();
  });

  Future<void> abrirPanel(WidgetTester tester, {MatchSheet? guardada}) async {
    SharedPreferences.setMockInitialValues({
      'session_kind': 'account',
      'session_rut': testAccount('turno')['rut'] as String,
      if (guardada != null)
        MatchSheetStore.storageKey:
            jsonEncode({guardada.matchId: guardada.toJson()}),
    });
    await tester.runAsync(() async {
      await tester.pumpWidget(
          LigaSurApp(repository: SampleLeagueRepository(DiskBundle())));
      await waitForApp(tester);
    });
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(AppBottomNav), matching: find.text('Más')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Panel del turno'));
    await tester.pumpAndSettle();
    final chip = find.descendant(
        of: find.byKey(const ValueKey('turno-series')),
        matching: find.text('Primera'));
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
  }

  Finder tarjeta(Match m) => find.byKey(ValueKey('papeleta-${m.id}'));
  Finder enTarjeta(Match m, Finder f) =>
      find.descendant(of: tarjeta(m), matching: f);

  testWidgets('sin papeletas empezadas: "Sin empezar" y "Empezar papeleta"',
      (tester) async {
    phone(tester);
    await abrirPanel(tester);
    expect(find.text(TurnoPage.readyTitle), findsOneWidget);
    for (final m in pendientes) {
      await tester.ensureVisible(tarjeta(m));
      expect(enTarjeta(m, find.text('Sin empezar')), findsOneWidget);
      expect(enTarjeta(m, find.text(TurnoPage.startLabel)), findsOneWidget);
    }
  });

  testWidgets('la papeleta guardada en el teléfono muestra su paso',
      (tester) async {
    phone(tester);
    await abrirPanel(tester, guardada: armada(enCurso, firmados: 18));
    await tester.ensureVisible(tarjeta(enCurso));
    expect(enTarjeta(enCurso, find.text('Paso 2 de 4: faltan 4 firmas')),
        findsOneWidget);
    expect(enTarjeta(enCurso, find.text(TurnoPage.continueLabel)),
        findsOneWidget);
    // "Continuar" abre la nueva papeleta en su paso: con los titulares
    // listos, Firmas (etapa 6.4) sobre Titulares y suplentes (6.3).
    final boton = enTarjeta(enCurso, find.text(TurnoPage.continueLabel));
    await tester.ensureVisible(boton);
    await tester.pumpAndSettle();
    await tester.tap(boton);
    await tester.pumpAndSettle();
    expect(find.byType(FirmasPage), findsOneWidget);
    expect(find.byType(PapeletaPage), findsNothing);
  });

  testWidgets('tocar la tarjeta sigue abriendo la papeleta de la etapa 4',
      (tester) async {
    phone(tester);
    await abrirPanel(tester);
    final hora = enTarjeta(enCurso, find.text(enCurso.time));
    await tester.ensureVisible(hora);
    await tester.pumpAndSettle();
    await tester.tap(hora);
    await tester.pumpAndSettle();
    expect(find.byType(PapeletaPage), findsOneWidget);
  });

  for (final size in const [Size(320, 568), Size(1280, 800)]) {
    testWidgets('sin desbordes a ${size.width.toInt()} px', (tester) async {
      phone(tester, size);
      await abrirPanel(tester, guardada: armada(enCurso, firmados: 18));
      await tester.ensureVisible(tarjeta(enCurso));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
