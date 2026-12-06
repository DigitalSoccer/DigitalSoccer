import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/league_repository.dart';
import 'package:anfa_chiguayante/data/match_sheet_store.dart';
import 'package:anfa_chiguayante/data/models/match_sheet.dart';
import 'package:anfa_chiguayante/features/turno/firmas_page.dart';
import 'package:anfa_chiguayante/features/turno/titulares_page.dart';
import 'package:anfa_chiguayante/main.dart';
import 'package:anfa_chiguayante/shared/app_bottom_nav.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Etapa 6.3: paso 1 de la nueva papeleta, "Titulares y suplentes".
void main() {
  final data = LeagueData.fromJson(
      jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
          as Map<String, dynamic>);
  final at = DateTime(2026, 12, 5, 15);
  final partido = data
      .matchesOf(round: data.currentRound, serieId: 'primera')
      .where((m) => m.status == MatchStatus.pendingReport)
      .first;
  final localSquad = data.squad(partido.homeId, partido.serieId);
  final visitaSquad = data.squad(partido.awayId, partido.serieId);
  final localName = data.club(partido.homeId)!.name;
  final visitaName = data.club(partido.awayId)!.name;

  group('textos', () {
    test('paso y contadores', () {
      expect(TitularesPage.eyebrow('A. Prat', 'U.L. Carrera'),
          'PASO 1 DE 4 · A. PRAT – U.L. CARRERA');
      expect(TitularesPage.startersCount(9), 'Titulares 9 de 11');
      expect(TitularesPage.substitutesCount(3), 'Suplentes 3');
    });

    test('aviso de titulares en frase completa', () {
      expect(TitularesPage.startersNotice('A. Prat', 11), isNull);
      expect(TitularesPage.startersNotice('A. Prat', 10),
          'Falta 1 titular en A. Prat. Puedes seguir igual.');
      expect(TitularesPage.startersNotice('A. Prat', 8),
          'Faltan 3 titulares en A. Prat. Puedes seguir igual.');
      expect(TitularesPage.startersNotice('A. Prat', 5),
          'Faltan 6 titulares en A. Prat. Con menos de 7 el partido no se '
          'puede jugar.');
    });
  });

  /// Entra como turno, abre el panel en Primera y toca "Empezar papeleta"
  /// (o "Continuar") del partido.
  Future<MatchSheetStore> abrir(WidgetTester tester,
      {MatchSheet? guardada, Match? match}) async {
    final m = match ?? partido;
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
        matching: find.text(data.serie(m.serieId)!.name));
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    final boton = find.descendant(
        of: find.byKey(ValueKey('papeleta-${m.id}')),
        matching: find.byKey(const ValueKey('turno-continuar')));
    await tester.ensureVisible(boton);
    await tester.pumpAndSettle();
    await tester.tap(boton);
    await tester.pumpAndSettle();
    // Con firmas, "Continuar" abre Firmas encima: se vuelve a Titulares.
    if (find.byType(FirmasPage).evaluate().isNotEmpty) {
      await tester.tap(find.bySemanticsLabel('Volver a Titulares'));
      await tester.pumpAndSettle();
    }
    expect(find.byType(TitularesPage), findsOneWidget);
    return MatchSheetScope.maybeOf(
        tester.element(find.byType(TitularesPage)))!;
  }

  Finder fila(String playerId) => find.byKey(ValueKey('titular-$playerId'));

  Future<void> marcar(WidgetTester tester, String playerId, String rol) async {
    final boton = find.descendant(
        of: fila(playerId), matching: find.byKey(ValueKey('rol-$rol')));
    await tester.ensureVisible(boton);
    await tester.pumpAndSettle();
    await tester.tap(boton);
    await tester.pumpAndSettle();
  }


  testWidgets('marca titular y suplente, y se guarda en el teléfono',
      (tester) async {
    phone(tester);
    final store = await abrir(tester);
    expect(find.text(TitularesPage.eyebrow(localName, visitaName)),
        findsOneWidget);
    expect(find.text('Titulares 0 de 11'), findsOneWidget);

    await marcar(tester, localSquad[0].id, 'Titular');
    await marcar(tester, localSquad[1].id, 'Suplente');
    expect(find.text('Titulares 1 de 11'), findsOneWidget);
    expect(find.text('Suplentes 1'), findsOneWidget);

    final sheet = store.sheetOf(partido.id)!;
    expect(sheet.entryOf(localSquad[0].id)!.role, LineupRole.starter);
    expect(sheet.entryOf(localSquad[1].id)!.role, LineupRole.substitute);
    expect(sheet.entryOf(localSquad[0].id)!.side, Side.home);

    // Guardado en el teléfono al instante.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(MatchSheetStore.storageKey), contains(localSquad[0].id));
  });

  testWidgets('tocar de nuevo deja al jugador sin marcar; se cambia de rol',
      (tester) async {
    phone(tester);
    final store = await abrir(tester);
    await marcar(tester, localSquad[0].id, 'Titular');
    await marcar(tester, localSquad[0].id, 'Suplente');
    expect(store.sheetOf(partido.id)!.entryOf(localSquad[0].id)!.role,
        LineupRole.substitute);
    await marcar(tester, localSquad[0].id, 'Suplente');
    expect(store.sheetOf(partido.id)!.entryOf(localSquad[0].id), isNull);
  });

  testWidgets('no deja un titular 12: avisa en frase completa',
      (tester) async {
    phone(tester);
    var s = MatchSheet(matchId: partido.id);
    for (var i = 0; i < 11; i++) {
      s = s.setRole(localSquad[i].id, Side.home, LineupRole.starter, at: at);
    }
    final store = await abrir(tester, guardada: s);
    expect(find.text('Titulares 11 de 11'), findsOneWidget);
    expect(find.byKey(const ValueKey('titulares-aviso')), findsNothing);
    await marcar(tester, localSquad[11].id, 'Titular');
    expect(find.text('Ya hay 11 titulares. Pasa uno a suplente primero.'),
        findsOneWidget);
    expect(store.sheetOf(partido.id)!.startersOf(Side.home), 11);
  });

  testWidgets('faltan titulares: avisa y deja seguir', (tester) async {
    phone(tester);
    await abrir(tester);
    expect(
        find.text(TitularesPage.startersNotice(localName, 0)!), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('paso-siguiente')));
    await tester.pumpAndSettle();
    expect(find.byType(FirmasPage), findsOneWidget);
  });

  testWidgets('la pestaña del otro equipo muestra solo su plantel',
      (tester) async {
    phone(tester);
    final store = await abrir(tester);
    expect(fila(localSquad[0].id), findsOneWidget);
    expect(fila(visitaSquad[0].id), findsNothing);
    await tester.tap(find.descendant(
        of: find.byKey(const ValueKey('titulares-equipos')),
        matching: find.text(visitaName)));
    await tester.pumpAndSettle();
    expect(fila(localSquad[0].id), findsNothing);
    await marcar(tester, visitaSquad[0].id, 'Titular');
    expect(store.sheetOf(partido.id)!.entryOf(visitaSquad[0].id)!.side,
        Side.away);
    expect(find.text('Titulares 1 de 11'), findsOneWidget);
  });

  testWidgets('el buscador filtra por nombre o número', (tester) async {
    phone(tester);
    await abrir(tester);
    final buscado = localSquad[3];
    await tester.enterText(
        find.byKey(const ValueKey('titulares-buscar')), buscado.name);
    await tester.pumpAndSettle();
    expect(fila(buscado.id), findsOneWidget);
    expect(fila(localSquad[0].id), findsNothing);
    await tester.enterText(
        find.byKey(const ValueKey('titulares-buscar')), '${buscado.number}');
    await tester.pumpAndSettle();
    expect(fila(buscado.id), findsOneWidget);
    await tester.enterText(
        find.byKey(const ValueKey('titulares-buscar')), 'zzzz');
    await tester.pumpAndSettle();
    expect(find.text(TitularesPage.noResults), findsOneWidget);
  });

  testWidgets('quien ya firmó no se desmarca sin anular la firma',
      (tester) async {
    phone(tester);
    const firma = [
      [100, 500, 200, 400, 300, 600, 400, 300, 500, 650, 600, 350, 700, 500, 800, 450],
    ];
    final s = MatchSheet(matchId: partido.id)
        .setRole(localSquad[0].id, Side.home, LineupRole.starter, at: at)
        .sign(localSquad[0].id, shirt: 9, strokes: firma, at: at);
    final store = await abrir(tester, guardada: s);
    await marcar(tester, localSquad[0].id, 'Titular');
    expect(find.text('Ese jugador ya firmó: anula su firma primero.'),
        findsOneWidget);
    expect(store.sheetOf(partido.id)!.entryOf(localSquad[0].id), isNotNull);
  });

  testWidgets('suspendido: en rojo con "Suspendido en esta fecha"',
      (tester) async {
    // Un partido pendiente de la fecha con un suspendido en el local.
    final conSuspendido = [
      for (final serie in data.series)
        ...data
            .matchesOf(round: data.currentRound, serieId: serie.id)
            .where((m) =>
                m.status == MatchStatus.pendingReport &&
                data.suspendedForMatch(m.id, m.homeId).isNotEmpty),
    ].first;
    final ids = data.suspendedForMatch(conSuspendido.id, conSuspendido.homeId);
    phone(tester);
    await abrir(tester, match: conSuspendido);
    for (final id in ids) {
      await tester.ensureVisible(fila(id));
      expect(
          find.descendant(
              of: fila(id), matching: find.text(TitularesPage.suspendedLabel)),
          findsOneWidget);
    }
    // Se puede marcar igual (TODO(asociación): si se bloquea).
    await marcar(tester, ids.first, 'Titular');
    expect(find.text('Titulares 1 de 11'), findsOneWidget);
  });

  for (final size in const [Size(320, 568), Size(1280, 800)]) {
    testWidgets('sin desbordes a ${size.width.toInt()} px', (tester) async {
      phone(tester, size);
      await abrir(tester);
      await marcar(tester, localSquad[0].id, 'Titular');
      final scroll = find.byKey(const ValueKey('titulares-lista'));
      await tester.drag(scroll, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
