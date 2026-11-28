import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/league_repository.dart';
import 'package:anfa_chiguayante/features/admin/admin_page.dart';
import 'package:anfa_chiguayante/features/jugador/jugador_page.dart';
import 'package:anfa_chiguayante/features/mas/mas_page.dart';
import 'package:anfa_chiguayante/features/papeleta/papeleta_page.dart';
import 'package:anfa_chiguayante/features/turno/turno_page.dart';
import 'package:anfa_chiguayante/main.dart';
import 'package:anfa_chiguayante/shared/app_bottom_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Cuentas de prueba pedidas por Diego (2026-11-28): se entra con RUT y
/// clave en la pantalla de ingreso y cada una abre con su perfil.
void main() {
  final data = LeagueData.fromJson(
    jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  final current = data.currentRound;
  UserAccount byRut(String rut) => data.users.firstWhere((u) => u.rut == rut);
  final diego = byRut('15.555.555-5');
  final pending = data
      .fixture(current, 'primera')
      .firstWhere((m) => m.status == MatchStatus.pendingReport);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SampleLeagueRepository.overrideSendingTimeForTesting(Duration.zero);
  });
  tearDown(() => SampleLeagueRepository.overrideSendingTimeForTesting(null));

  // Pantalla alta: las tarjetas y la papeleta quedan construidas.
  const tall = Size(390, 2400);

  /// La app completa, esperando la carga del JSON y de la sesión.
  Future<SampleLeagueRepository> pumpFull(WidgetTester tester) async {
    final repo = SampleLeagueRepository(DiskBundle());
    await tester.runAsync(() async {
      await tester.pumpWidget(LigaSurApp(repository: repo));
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
    return repo;
  }

  /// Ingreso con RUT y clave escritos como lo haría una persona.
  Future<void> login(WidgetTester tester, String rut, String password) async {
    expect(find.text('Ingresa a tu cuenta'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), rut);
    await tester.enterText(find.byType(TextField).at(1), password);
    await tester.ensureVisible(find.text('Iniciar sesión'));
    await tester.tap(find.text('Iniciar sesión'));
    await tester.pumpAndSettle();
    expect(find.text('RUT o clave incorrectos.'), findsNothing);
  }

  Future<void> openMas(WidgetTester tester) async {
    await tester.tap(find.descendant(
        of: find.byType(AppBottomNav), matching: find.text('Más')));
    await tester.pumpAndSettle();
  }

  Future<void> tapVisible(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f, warnIfMissed: false);
    await tester.pumpAndSettle();
  }

  final jugador = find.byType(JugadorPage);
  Finder inZone(String key, Finder f) => find.descendant(
      of: find.descendant(of: jugador, matching: find.byKey(ValueKey(key))),
      matching: f);
  String statValue(WidgetTester tester, String key) => tester
      .widget<Text>(inZone('jugador-$key', find.byType(Text)).first)
      .data!;

  testWidgets('Diego: jugador sin suscripción con su perfil de Segunda de '
      'U.L. Carrera', (tester) async {
    phone(tester, tall);
    await pumpFull(tester);
    // El ingreso ignora puntos y guion.
    await login(tester, '15555555-5', 'diego');
    await openMas(tester);

    expect(find.text('Diego'), findsOneWidget);
    expect(find.text(MasPage.profileLabel(diego.profile)), findsOneWidget);
    expect(find.text(r'Hazte suscriptor por $1.000'), findsOneWidget);
    expect(find.text(MasPage.profileUnsubscribed), findsOneWidget);
    expect(find.text('Panel del turno'), findsNothing);
    expect(find.text('Panel de administración'), findsNothing);

    await tapVisible(tester, find.text('Mi perfil de jugador'));
    expect(jugador, findsOneWidget);
    expect(tester.widget<JugadorPage>(jugador).playerId, diego.playerId);

    final p = data.player(diego.playerId)!;
    expect(inZone('jugador-tarjeta', find.text('Diego Fuentes R.')),
        findsOneWidget);
    expect(inZone('jugador-tarjeta', find.text('SEGUNDA')), findsOneWidget);
    expect(inZone('jugador-club', find.text('U.L. Carrera')), findsOneWidget);

    // Cifras con datos, calculadas desde los partidos.
    final s = data.playerStats(p.id);
    expect(statValue(tester, 'partidos'), '${s.matches}');
    expect(statValue(tester, 'goles'), '${s.goals}');
    expect(statValue(tester, 'amarillas'), '${s.yellows}');
    expect(statValue(tester, 'rojas'), '${s.reds}');
    expect(s.matches, greaterThan(0));
    expect(s.goals, greaterThan(0));

    // Sin suscripción: asistencia bloqueada y la invitación.
    expect(inZone('jugador-asistencia-bloqueada', find.byType(Icon)),
        findsWidgets);
    expect(inZone('jugador-suscribirse',
        find.text(r'Hazte suscriptor por $1.000')), findsOneWidget);
  });

  testWidgets('Cesar: administrador, ve "Panel de administración"',
      (tester) async {
    phone(tester, tall);
    await pumpFull(tester);
    await login(tester, '16.666.666-6', 'cesar');
    await openMas(tester);

    expect(find.text('Cesar'), findsOneWidget);
    expect(find.text('VER LA APP COMO'), findsOneWidget);
    expect(find.text('Panel de administración'), findsOneWidget);
    expect(find.text('Panel del turno'), findsOneWidget);
    expect(find.text('Mi perfil de jugador'), findsNothing);

    await tapVisible(tester, find.text('Panel de administración'));
    expect(find.byType(AdminPage), findsOneWidget);
    expect(find.text(AdminPage.title), findsWidgets);
  });

  testWidgets('Roberto: turno de A. Prat, llena y envía una papeleta '
      'pendiente', (tester) async {
    phone(tester, tall);
    final repo = await pumpFull(tester);
    await login(tester, '17.777.777-7', 'roberto');
    await openMas(tester);

    expect(find.text('Roberto'), findsOneWidget);
    expect(find.text('Perfil Turno'), findsOneWidget);
    // Sin jugador: sin "Mi perfil".
    expect(find.text('Mi perfil de jugador'), findsNothing);
    expect(find.text('Panel de administración'), findsNothing);

    await tapVisible(tester, find.text('Panel del turno'));
    final turno = find.byType(TurnoPage);
    expect(turno, findsOneWidget);
    expect(
        find.descendant(
            of: turno, matching: find.text('Club en turno: A. Prat')),
        findsOneWidget);
    expect(
        find.descendant(
            of: turno, matching: find.text('PERFIL TURNO · FECHA $current')),
        findsOneWidget);

    await tapVisible(
        tester,
        find.descendant(
            of: find.byKey(const ValueKey('turno-series')),
            matching: find.text('Primera')));
    await tapVisible(tester, find.byKey(ValueKey('papeleta-${pending.id}')));
    expect(find.byType(PapeletaPage), findsOneWidget);

    // Puede llenarla: un gol del local y enviar (con confirmación).
    final homeName = data.club(pending.homeId)!.name;
    await tester.tap(find.bySemanticsLabel('Sumar gol a $homeName'));
    await tester.pumpAndSettle();
    final send = find.byKey(const ValueKey('papeleta-enviar'));
    await tapVisible(tester, send);
    await tester.tap(find.descendant(
        of: find.byKey(const ValueKey('papeleta-confirmacion')),
        matching: find.text(PapeletaPage.confirmSend)));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('papeleta-enviada')), findsOneWidget);
    expect(send, findsNothing);
    final latest = repo.latest.value!;
    expect(latest.match(pending.id)!.status, MatchStatus.pendingValidation);
    expect(latest.scoresheet(pending.id)!.homeGoals, 1);
  });

  testWidgets('clave equivocada de una cuenta nueva: no entra',
      (tester) async {
    phone(tester);
    await pumpFull(tester);
    await tester.enterText(find.byType(TextField).at(0), '17.777.777-7');
    await tester.enterText(find.byType(TextField).at(1), 'Roberto');
    await tester.ensureVisible(find.text('Iniciar sesión'));
    await tester.tap(find.text('Iniciar sesión'));
    await tester.pumpAndSettle();
    expect(find.text('RUT o clave incorrectos.'), findsOneWidget);
  });
}
