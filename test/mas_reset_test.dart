import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/core/session.dart';
import 'package:anfa_chiguayante/core/theme.dart';
import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/league_repository.dart';
import 'package:anfa_chiguayante/data/league_scope.dart';
import 'package:anfa_chiguayante/features/mas/mas_page.dart';
import 'package:anfa_chiguayante/main.dart';
import 'package:anfa_chiguayante/shared/app_bottom_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Etapa 4 (decisión de Diego): "Reiniciar demostración" al final de Más,
/// solo con los datos de ejemplo y para cualquier perfil.
void main() {
  final data = LeagueData.fromJson(
    jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  final pending = data
      .fixture(data.currentRound, 'primera')
      .firstWhere((m) => m.status == MatchStatus.pendingReport);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SampleLeagueRepository.overrideSendingTimeForTesting(Duration.zero);
  });
  tearDown(() => SampleLeagueRepository.overrideSendingTimeForTesting(null));

  final reset = find.byKey(const ValueKey('mas-reiniciar'));
  final dialog = find.byKey(const ValueKey('mas-reiniciar-confirmacion'));
  Finder inReset(Finder f) => find.descendant(of: reset, matching: f);
  Finder inDialog(Finder f) => find.descendant(of: dialog, matching: f);
  Finder inSnackBar(Finder f) =>
      find.descendant(of: find.byType(SnackBar), matching: f);
  TextButton button(WidgetTester tester) => tester.widget<TextButton>(reset);

  Map<String, Object> account(String profile) => {
        'session_kind': 'account',
        'session_rut': testAccount(profile)['rut'] as String,
      };

  /// Deja pasar el tiempo real (lectura del archivo de muestra).
  Future<void> settleAsync(WidgetTester tester) async {
    await tester.runAsync(() async {
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
  }

  Future<T> pumpFull<T extends LeagueRepository>(
      WidgetTester tester, T repo) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(LigaSurApp(repository: repo));
    });
    await settleAsync(tester);
    return repo;
  }

  Future<void> openMas(WidgetTester tester) async {
    await tester.tap(find.descendant(
        of: find.byType(AppBottomNav), matching: find.text('Más')));
    await tester.pumpAndSettle();
  }

  /// Baja hasta el botón (en pantallas bajas la lista aún no lo arma).
  Future<void> showReset(WidgetTester tester) async {
    await tester.scrollUntilVisible(reset, 200,
        scrollable: find
            .descendant(
                of: find.byType(MasPage), matching: find.byType(Scrollable))
            .first);
    await tester.pumpAndSettle();
  }

  Future<void> tapReset(WidgetTester tester) async {
    await showReset(tester);
    await tester.tap(reset);
    await tester.pumpAndSettle();
  }

  SessionController sessionOf(WidgetTester tester) =>
      SessionScope.of(tester.element(find.byType(MasPage)));

  group('visible para cualquier perfil con datos de ejemplo', () {
    final cases = <String, Map<String, Object> Function()>{
      'visitante sin club': () => {'session_kind': 'visitor'},
      'visitante con club': () =>
          {'session_kind': 'visitor', 'session_club': 'mg'},
      'jugador': () => account('jugador'),
      'suscriptor': () => account('suscriptor'),
      'turno': () => account('turno'),
      'administrador': () => account('admin'),
    };
    cases.forEach((name, prefs) {
      testWidgets('$name: al final, bajo el botón de sesión', (tester) async {
        SharedPreferences.setMockInitialValues(prefs());
        phone(tester);
        await pumpFull(tester, SampleLeagueRepository(DiskBundle()));
        await openMas(tester);
        await showReset(tester);

        expect(reset, findsOneWidget);
        expect(inReset(find.text(MasPage.resetLabel)), findsOneWidget);
        expect(MasPage.resetLabel, 'Reiniciar demostración');
        final session = find.text(
            name.startsWith('visitante') ? 'Iniciar sesión' : 'Cerrar sesión');
        final footer = find.text(
            'Liga SUR · Asociación de Fútbol Caupolicán – Chiguayante');
        final rect = tester.getRect(reset);
        expect(rect.top,
            greaterThan(tester.getRect(find.byType(OutlinedButton)).bottom));
        expect(tester.getRect(session).center.dy, lessThan(rect.top));
        expect(rect.bottom, lessThan(tester.getRect(footer).top));
        // Botón de texto discreto, del color secundario del tema.
        expect(
            button(tester).style!.foregroundColor!.resolve({}),
            AppColors.light.textMuted);
        expect(button(tester).onPressed, isNotNull);
      });
    });
  });

  testWidgets('solo con la bandera de datos de ejemplo', (tester) async {
    final session = SessionController();
    unawaited(session.enterAsVisitor(null));
    Future<void> pumpMas(bool sampleData) async {
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        builder: (context, child) => SessionScope(
          controller: session,
          child: LeagueScope(
            data: data,
            repository: SampleLeagueRepository(DiskBundle()),
            child: child!,
          ),
        ),
        home: Scaffold(body: MasPage(sampleData: sampleData)),
      ));
      await tester.pumpAndSettle();
    }

    phone(tester);
    await pumpMas(false);
    expect(reset, findsNothing);
    expect(find.text(MasPage.resetLabel), findsNothing);
    await pumpMas(true);
    expect(reset, findsOneWidget);
  });

  testWidgets('pide confirmación; "Cancelar" no reinicia', (tester) async {
    SharedPreferences.setMockInitialValues(account('suscriptor'));
    phone(tester);
    final repo = await pumpFull(tester, _ControlledRepository());
    await openMas(tester);
    await tapReset(tester);

    expect(dialog, findsOneWidget);
    expect(inDialog(find.text('¿Reiniciar demostración?')), findsOneWidget);
    expect(
        inDialog(find.text('Se borran las papeletas enviadas y validadas en '
            'este teléfono y la app vuelve a los datos de ejemplo.')),
        findsOneWidget);
    expect(inDialog(find.text('Cancelar')), findsOneWidget);
    expect(inDialog(find.text('Reiniciar')), findsOneWidget);

    await tester.tap(inDialog(find.text('Cancelar')));
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    expect(repo.calls, 0);
    expect(find.byType(SnackBar), findsNothing);
    expect(inReset(find.text(MasPage.resetLabel)), findsOneWidget);
  });

  testWidgets('"Reiniciar": estado mientras reinicia, sin doble toque; borra '
      'los borradores y avisa al terminar', (tester) async {
    SharedPreferences.setMockInitialValues(account('turno'));
    phone(tester);
    final repo = await pumpFull(tester, _ControlledRepository());
    await openMas(tester);
    final session = sessionOf(tester);
    session.saveDraft('papeleta-${pending.id}', 'borrador');

    await tapReset(tester);
    await tester.tap(inDialog(find.text('Reiniciar')));
    // Cierra la confirmación (el indicador no deja usar pumpAndSettle).
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(repo.calls, 1);
    expect(inReset(find.text(MasPage.resetting)), findsOneWidget);
    expect(MasPage.resetting, 'Reiniciando…');
    expect(inReset(find.byType(CircularProgressIndicator)), findsOneWidget);
    expect(button(tester).onPressed, isNull);
    // Un segundo toque no hace nada (ni abre otra confirmación).
    await tester.tap(reset, warnIfMissed: false);
    await tester.pump();
    expect(dialog, findsNothing);
    expect(repo.calls, 1);
    // Los borradores se descartan al terminar.
    expect(session.draft<String>('papeleta-${pending.id}'), 'borrador');

    repo.finish();
    await tester.pumpAndSettle();
    expect(inSnackBar(find.text('Demostración reiniciada')), findsOneWidget);
    expect(session.draft<String>('papeleta-${pending.id}'), isNull);
    expect(inReset(find.text(MasPage.resetLabel)), findsOneWidget);
    expect(button(tester).onPressed, isNotNull);
    // La sesión sigue abierta.
    expect(session.session, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('si falla, lo avisa, deja los borradores y se puede reintentar',
      (tester) async {
    SharedPreferences.setMockInitialValues(account('turno'));
    phone(tester);
    final repo = await pumpFull(tester, _ControlledRepository(fail: true));
    await openMas(tester);
    final session = sessionOf(tester);
    session.saveDraft('papeleta-${pending.id}', 'borrador');

    await tapReset(tester);
    await tester.tap(inDialog(find.text('Reiniciar')));
    await tester.pump();
    repo.finish();
    await tester.pumpAndSettle();

    expect(inSnackBar(find.text(MasPage.resetError)), findsOneWidget);
    expect(session.draft<String>('papeleta-${pending.id}'), 'borrador');
    expect(button(tester).onPressed, isNotNull);
    await tapReset(tester);
    expect(dialog, findsOneWidget);
  });

  testWidgets('de punta a punta: la papeleta enviada vuelve a pendiente',
      (tester) async {
    SharedPreferences.setMockInitialValues(account('turno'));
    phone(tester);
    final repo =
        await pumpFull(tester, SampleLeagueRepository(DiskBundle()));
    await tester.runAsync(() => repo.submitScoresheet(
        Scoresheet(matchId: pending.id, homeGoals: 0, awayGoals: 0)));
    await settleAsync(tester);
    expect(repo.latest.value!.scoresheet(pending.id), isNotNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(SampleLeagueRepository.storageKey), isNotEmpty);

    await openMas(tester);
    await tapReset(tester);
    await tester.tap(inDialog(find.text('Reiniciar')));
    await settleAsync(tester);

    final after = LeagueScope.of(tester.element(find.byType(MasPage)));
    expect(after.scoresheet(pending.id), isNull);
    expect(after.match(pending.id)!.status, MatchStatus.pendingReport);
    expect(prefs.getStringList(SampleLeagueRepository.storageKey), isNull);
    expect(inSnackBar(find.text('Demostración reiniciada')), findsOneWidget);
  });

  group('tamaños y modo oscuro', () {
    for (final (size, scale) in const [
      (Size(320, 640), 1.0),
      (Size(320, 640), 1.5),
      (Size(1280, 800), 1.0),
    ]) {
      testWidgets('sin desbordes a ${size.width.toInt()} px y letra $scale',
          (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        SharedPreferences.setMockInitialValues(account('admin'));
        phone(tester, size);
        final repo = await pumpFull(tester, _ControlledRepository());
        await openMas(tester);
        await showReset(tester);
        expect(tester.takeException(), isNull);

        await tapReset(tester);
        expect(tester.takeException(), isNull);
        await tester.tap(inDialog(find.text('Reiniciar')));
        await tester.pump();
        await tester.pump();
        expect(inReset(find.text(MasPage.resetting)), findsOneWidget);
        expect(tester.takeException(), isNull);
        repo.finish();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('modo oscuro: colores del tema', (tester) async {
      SharedPreferences.setMockInitialValues(
          {...account('suscriptor'), 'appearance': 'dark'});
      phone(tester);
      await pumpFull(tester, _ControlledRepository());
      await openMas(tester);
      expect(Theme.of(tester.element(reset)).brightness, Brightness.dark);
      expect(button(tester).style!.foregroundColor!.resolve({}),
          AppColors.dark.textMuted);
      await tapReset(tester);
      final alert = tester.widget<AlertDialog>(dialog);
      expect(alert.backgroundColor, AppColors.dark.surface);
      expect(tester.takeException(), isNull);
    });
  });
}

/// Repositorio de muestra cuyo reinicio termina (o falla) cuando la prueba
/// lo pide con [finish].
class _ControlledRepository extends SampleLeagueRepository {
  final bool fail;
  int calls = 0;
  Completer<void>? _pending;

  _ControlledRepository({this.fail = false}) : super(DiskBundle());

  void finish() {
    final c = _pending!;
    _pending = null;
    fail ? c.completeError(StateError('reinicio de prueba')) : c.complete();
  }

  @override
  Future<void> resetDemo() {
    calls++;
    _pending = Completer<void>();
    return _pending!.future;
  }
}
