import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/league_repository.dart';
import 'package:anfa_chiguayante/data/match_sheet_store.dart';
import 'package:anfa_chiguayante/data/models/match_sheet.dart';
import 'package:anfa_chiguayante/features/turno/firmar_page.dart';
import 'package:anfa_chiguayante/features/turno/firmas_page.dart';
import 'package:anfa_chiguayante/features/turno/titulares_page.dart';
import 'package:anfa_chiguayante/features/turno/turno_page.dart';
import 'package:anfa_chiguayante/main.dart';
import 'package:anfa_chiguayante/shared/app_bottom_nav.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Etapa 6.4: paso 2 de la nueva papeleta, "Firmas", y la pantalla para
/// firmar.
void main() {
  final data = LeagueData.fromJson(
      jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
          as Map<String, dynamic>);
  final at = DateTime(2026, 12, 5, 15, 38);
  const firma = [
    [100, 500, 200, 400, 300, 600, 400, 300, 500, 650, 600, 350, 700, 500, 800, 450],
  ];
  final partido = data
      .matchesOf(round: data.currentRound, serieId: 'primera')
      .where((m) => m.status == MatchStatus.pendingReport)
      .first;
  final local = data.squad(partido.homeId, partido.serieId);
  final visita = data.squad(partido.awayId, partido.serieId);

  /// 11 titulares por lado, 1 suplente local y [firmados] firmas locales.
  MatchSheet armada({int firmados = 0}) {
    var s = MatchSheet(matchId: partido.id);
    for (var i = 0; i < 11; i++) {
      s = s.setRole(local[i].id, Side.home, LineupRole.starter, at: at);
      s = s.setRole(visita[i].id, Side.away, LineupRole.starter, at: at);
    }
    s = s.setRole(local[11].id, Side.home, LineupRole.substitute, at: at);
    for (var i = 0; i < firmados; i++) {
      s = s.sign(local[i].id, shirt: i + 1, strokes: firma, at: at);
    }
    return s;
  }

  group('textos', () {
    test('pestaña, avance, estado y aviso', () {
      expect(FirmasPage.eyebrow('A. Prat', 'U.L. Carrera'),
          'PASO 2 DE 4 · A. PRAT – U.L. CARRERA');
      expect(FirmasPage.tab('A. Prat', 13, 15), 'A. Prat · 13 de 15');
      expect(FirmasPage.progress(18, 22), '18 de 22 jugadores firmaron');
      expect(FirmasPage.pending(LineupRole.starter), 'Titular · falta firmar');
      expect(
          FirmasPage.pending(LineupRole.substitute), 'Suplente · falta firmar');
      expect(
          FirmasPage.signedAt(Signature(strokes: firma, signedAt: at)),
          'Firmó 15:38');
      expect(
          FirmasPage.signedAt(
              Signature(strokes: firma, signedAt: at, late: true)),
          'Firmó atrasado 15:38');
      expect(FirmasPage.footerNotice(0), isNull);
      expect(FirmasPage.footerNotice(1),
          'Falta 1 firma. Puedes seguir y hacer firmar a los atrasados hasta '
          'el entretiempo.');
      expect(FirmasPage.footerNotice(4), startsWith('Faltan 4 firmas.'));
      expect(FirmarPage.eyebrow('A. Prat', LineupRole.starter),
          'A. PRAT · TITULAR');
    });
  });

  /// Entra como turno y toca "Continuar" del partido con [guardada].
  Future<MatchSheetStore> abrir(WidgetTester tester, MatchSheet guardada,
      {Size size = const Size(390, 844)}) async {
    phone(tester, size);
    SharedPreferences.setMockInitialValues({
      'session_kind': 'account',
      'session_rut': testAccount('turno')['rut'] as String,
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
    final boton = find.descendant(
        of: find.byKey(ValueKey('papeleta-${partido.id}')),
        matching: find.byKey(const ValueKey('turno-continuar')));
    await tester.ensureVisible(boton);
    await tester.pumpAndSettle();
    await tester.tap(boton);
    await tester.pumpAndSettle();
    return MatchSheetScope.maybeOf(
        tester.element(find.byType(FirmasPage)))!;
  }

  Finder fila(String playerId) => find.byKey(ValueKey('firma-$playerId'));

  /// Dibuja una firma de 10 puntos en el recuadro.
  Future<void> firmar(WidgetTester tester) async {
    final pad = find.byKey(const ValueKey('firmar-recuadro'));
    await tester.ensureVisible(pad);
    await tester.pumpAndSettle();
    final start = tester.getTopLeft(pad) + const Offset(30, 120);
    final g = await tester.startGesture(start);
    for (var i = 0; i < 10; i++) {
      await g.moveBy(Offset(20, i.isEven ? -25 : 25));
    }
    await g.up();
    await tester.pump();
  }

  Future<void> tocar(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  testWidgets('con los 11 titulares, Continuar abre Firmas sobre Titulares',
      (tester) async {
    await abrir(tester, armada());
    expect(find.byType(FirmasPage), findsOneWidget);
    expect(find.text(FirmasPage.progress(0, 23)), findsOneWidget);
    expect(find.text(FirmasPage.footerNotice(23)!), findsOneWidget);
    // "‹ Titulares" vuelve al paso anterior.
    await tester.tap(find.bySemanticsLabel('Volver a Titulares'));
    await tester.pumpAndSettle();
    expect(find.byType(TitularesPage), findsOneWidget);
  });

  testWidgets('un jugador firma y queda en la lista con su número',
      (tester) async {
    final store = await abrir(tester, armada());
    final jugador = local[0];
    await tocar(tester,
        find.descendant(of: fila(jugador.id), matching: find.byKey(const ValueKey('firmar'))));
    expect(find.byType(FirmarPage), findsOneWidget);
    expect(find.text(jugador.name), findsOneWidget);
    // Trae el número de su inscripción; lo cambia por el del día.
    await tester.enterText(find.byKey(const ValueKey('firmar-camiseta')), '10');
    await firmar(tester);
    await tocar(tester, find.byKey(const ValueKey('firmar-listo')));

    expect(find.byType(FirmarPage), findsNothing);
    final entry = store.sheetOf(partido.id)!.entryOf(jugador.id)!;
    expect(entry.signed, isTrue);
    expect(entry.shirt, 10);
    expect(entry.signature!.isEnough, isTrue);
    expect(find.text(FirmasPage.progress(1, 23)), findsOneWidget);
    expect(
        find.descendant(of: fila(jugador.id), matching: find.text('10')),
        findsOneWidget);
    expect(
        find.descendant(
            of: fila(jugador.id),
            matching: find.textContaining('Firmó ')),
        findsOneWidget);
  });

  testWidgets('"Listo" sin firmar avisa "Falta la firma."; Borrar limpia',
      (tester) async {
    final store = await abrir(tester, armada());
    await tocar(tester,
        find.descendant(of: fila(local[0].id), matching: find.byKey(const ValueKey('firmar'))));
    await tocar(tester, find.byKey(const ValueKey('firmar-listo')));
    expect(find.text('Falta la firma.'), findsOneWidget);
    await firmar(tester);
    await tocar(tester, find.byKey(const ValueKey('firmar-borrar')));
    expect(find.text(FirmarPage.padHint), findsOneWidget);
    await tocar(tester, find.byKey(const ValueKey('firmar-listo')));
    expect(find.text('Falta la firma.'), findsOneWidget);
    expect(store.sheetOf(partido.id)!.entryOf(local[0].id)!.signed, isFalse);
  });

  testWidgets('número repetido en el equipo o vacío: no deja firmar',
      (tester) async {
    final store = await abrir(tester, armada(firmados: 1));
    await tocar(tester,
        find.descendant(of: fila(local[1].id), matching: find.byKey(const ValueKey('firmar'))));
    await tester.enterText(find.byKey(const ValueKey('firmar-camiseta')), '1');
    await firmar(tester);
    await tocar(tester, find.byKey(const ValueKey('firmar-listo')));
    expect(find.text('El 1 ya lo tiene otro jugador de este equipo.'),
        findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('firmar-camiseta')), '');
    await tocar(tester, find.byKey(const ValueKey('firmar-listo')));
    expect(find.text(FirmarPage.missingShirt), findsOneWidget);
    expect(store.sheetOf(partido.id)!.entryOf(local[1].id)!.signed, isFalse);
  });

  testWidgets('Cancelar no guarda la firma', (tester) async {
    final store = await abrir(tester, armada());
    await tocar(tester,
        find.descendant(of: fila(local[0].id), matching: find.byKey(const ValueKey('firmar'))));
    await firmar(tester);
    await tocar(tester, find.byKey(const ValueKey('firmar-cancelar')));
    expect(find.byType(FirmasPage), findsOneWidget);
    expect(store.sheetOf(partido.id)!.entryOf(local[0].id)!.signed, isFalse);
  });

  testWidgets('anular firma: vuelve a faltar y queda en el historial',
      (tester) async {
    final store = await abrir(tester, armada(firmados: 2));
    expect(find.text(FirmasPage.progress(2, 23)), findsOneWidget);
    await tocar(tester, fila(local[0].id));
    // "Cerrar" no cambia nada.
    await tocar(tester, find.byKey(const ValueKey('firma-cerrar')));
    expect(store.sheetOf(partido.id)!.entryOf(local[0].id)!.signed, isTrue);
    await tocar(tester, fila(local[0].id));
    await tocar(tester, find.byKey(const ValueKey('firma-anular')));
    final sheet = store.sheetOf(partido.id)!;
    expect(sheet.entryOf(local[0].id)!.signed, isFalse);
    expect(sheet.history.last.text, contains('Anuló la firma'));
    expect(find.text(FirmasPage.progress(1, 23)), findsOneWidget);
    expect(
        find.descendant(
            of: fila(local[0].id), matching: find.byKey(const ValueKey('firmar'))),
        findsOneWidget);
  });

  testWidgets('la pestaña del visitante muestra sus jugadores',
      (tester) async {
    await abrir(tester, armada());
    expect(fila(visita[0].id), findsNothing);
    await tester.tap(find.descendant(
        of: find.byKey(const ValueKey('firmas-equipos')),
        matching: find.textContaining(data.club(partido.awayId)!.name)));
    await tester.pumpAndSettle();
    expect(fila(visita[0].id), findsOneWidget);
    expect(fila(local[0].id), findsNothing);
  });

  testWidgets('Siguiente: Partido vuelve a la lista con el paso',
      (tester) async {
    await abrir(tester, armada(firmados: 3));
    await tocar(tester, find.byKey(const ValueKey('paso-siguiente')));
    expect(find.byType(FirmasPage), findsNothing);
    expect(find.byType(TurnoPage), findsOneWidget);
    expect(find.text('Paso 2 de 4: faltan 20 firmas'), findsOneWidget);
  });

  for (final size in const [
    Size(320, 568),
    Size(1280, 800),
    Size(844, 390),
  ]) {
    testWidgets('sin desbordes a ${size.width.toInt()}×${size.height.toInt()}',
        (tester) async {
      // De lado (teléfono girado para firmar): la lista del turno se abre
      // vertical y se gira después.
      final landscape = size.width > size.height;
      await abrir(tester, armada(firmados: 2),
          size: landscape ? const Size(390, 844) : size);
      if (landscape) {
        phone(tester, size);
        await tester.pumpAndSettle();
      }
      await tester.drag(
          find.byKey(const ValueKey('firmas-lista')), const Offset(0, -3000));
      await tester.pumpAndSettle();
      await tocar(
          tester,
          find
              .descendant(
                  of: fila(local[2].id),
                  matching: find.byKey(const ValueKey('firmar')))
              .first);
      expect(find.byType(FirmarPage), findsOneWidget);
      await firmar(tester);
      expect(tester.takeException(), isNull);
    });
  }
}
