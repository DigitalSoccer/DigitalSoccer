import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/core/session.dart';
import 'package:anfa_chiguayante/core/theme.dart';
import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/league_repository.dart';
import 'package:anfa_chiguayante/data/league_scope.dart';
import 'package:anfa_chiguayante/features/mas/mas_page.dart';
import 'package:anfa_chiguayante/features/partido/partido_page.dart';
import 'package:anfa_chiguayante/features/partidos/partidos_page.dart';
import 'package:anfa_chiguayante/features/turno/turno_access.dart';
import 'package:anfa_chiguayante/features/turno/turno_page.dart';
import 'package:anfa_chiguayante/main.dart';
import 'package:anfa_chiguayante/shared/app_bottom_nav.dart';
import 'package:anfa_chiguayante/shared/coming_soon.dart';
import 'package:anfa_chiguayante/shared/pill_chips.dart';
import 'package:anfa_chiguayante/shared/skeleton.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Etapa 4: "Papeletas de la fecha" (mockup "Turno").
void main() {
  final data = LeagueData.fromJson(
    jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  final current = data.currentRound;
  final turnoId = data.round(current)!.turnoClubId!;
  String clubName(String id) => data.club(id)!.name;
  List<Match> primera() => data.fixture(current, 'primera');

  final sent = primera()
      .firstWhere((m) => m.status == MatchStatus.pendingValidation);
  final suspended =
      primera().firstWhere((m) => m.status == MatchStatus.suspended);
  final pending =
      primera().firstWhere((m) => m.status == MatchStatus.pendingReport);

  /// Serie que debe abrir: la primera (orden de los chips) con pendientes.
  final defaultSerie = data.series.firstWhere((s) => data
      .matchesOf(round: current, serieId: s.id)
      .any((m) => m.status == MatchStatus.pendingReport));

  UserAccount user(String profile) =>
      data.users.firstWhere((u) => u.rut == testAccount(profile)['rut']);

  /// Papeleta de [match]: 11 presentes por lado y 2–1.
  Scoresheet sampleSheet(Match match) {
    final home = data.squad(match.homeId, match.serieId);
    final away = data.squad(match.awayId, match.serieId);
    return Scoresheet(
      matchId: match.id,
      homeGoals: 2,
      awayGoals: 1,
      home: [
        for (var i = 0; i < home.length; i++)
          ScoresheetLine(
              playerId: home[i].id, present: i < 11, goals: i == 8 ? 2 : 0),
      ],
      away: [
        for (var i = 0; i < away.length; i++)
          ScoresheetLine(
              playerId: away[i].id, present: i < 11, goals: i == 9 ? 1 : 0),
      ],
    );
  }

  void account(String profile, {Map<String, Object> extra = const {}}) =>
      SharedPreferences.setMockInitialValues({
        'session_kind': 'account',
        'session_rut': testAccount(profile)['rut'] as String,
        ...extra,
      });

  setUp(() {
    SampleLeagueRepository.overrideSendingTimeForTesting(Duration.zero);
  });
  tearDown(() => SampleLeagueRepository.overrideSendingTimeForTesting(null));

  final page = find.byType(TurnoPage);
  Finder inPage(Finder f) => find.descendant(of: page, matching: f);
  Finder card(Match m) => find.byKey(ValueKey('papeleta-${m.id}'));
  Finder inCard(Match m, Finder f) =>
      find.descendant(of: card(m), matching: f);
  final progress = find.byKey(const ValueKey('turno-avance'));
  Finder inProgress(String text) =>
      find.descendant(of: progress, matching: find.text(text));
  final placeholder = find.byType(ComingSoon);

  String selectedSerie(WidgetTester tester) => tester
      .widget<PillChips>(find.byKey(const ValueKey('turno-series')))
      .selected;

  Future<void> selectSerie(WidgetTester tester, String name) async {
    final chip = find.descendant(
        of: find.byKey(const ValueKey('turno-series')),
        matching: find.text(name));
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
  }

  Future<void> tapCard(WidgetTester tester, Match m) async {
    await tester.ensureVisible(card(m));
    await tester.pumpAndSettle();
    await tester.tap(card(m), warnIfMissed: false);
    await tester.pumpAndSettle();
  }

  /// La app completa con [repo] (o el de muestra), esperando la carga.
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

  Future<void> openMas(WidgetTester tester) async {
    await tester.tap(find.descendant(
        of: find.byType(AppBottomNav), matching: find.text('Más')));
    await tester.pumpAndSettle();
  }

  /// Más → "Panel del turno".
  Future<SampleLeagueRepository> openTurnoPanel(WidgetTester tester) async {
    final repo = await pumpFull(tester);
    await openMas(tester);
    await tester.tap(find.text('Panel del turno'));
    await tester.pumpAndSettle();
    expect(page, findsOneWidget);
    return repo;
  }

  // Pantalla alta: todas las tarjetas quedan construidas.
  const tall = Size(390, 1800);

  group('entrada y cabecera', () {
    testWidgets('Más → "Panel del turno" abre la pantalla dentro de Más',
        (tester) async {
      account('turno');
      phone(tester, tall);
      await openTurnoPanel(tester);

      expect(inPage(find.text('PERFIL TURNO · FECHA $current')),
          findsOneWidget);
      expect(inPage(find.text(TurnoPage.title)), findsOneWidget);
      expect(inPage(find.text('Club en turno: ${clubName(turnoId)}')),
          findsOneWidget);
      expect(inProgress(TurnoPage.progressTitle), findsOneWidget);
      expect(inPage(find.text(TurnoPage.offlineNotice)), findsOneWidget);
      // Sin el marcador temporal de la etapa 4.
      expect(placeholder, findsNothing);

      // La barra sigue a la vista, con Más activa.
      final nav = tester.widget<AppBottomNav>(find.byType(AppBottomNav));
      expect(nav.items[nav.selectedIndex].label, 'Más');

      await tester.tap(find.bySemanticsLabel('Volver'));
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      expect(find.byType(MasPage), findsOneWidget);
    });

    testWidgets('el administrador también entra desde Más', (tester) async {
      account('admin');
      phone(tester, tall);
      await openTurnoPanel(tester);
      expect(inPage(find.text('ADMINISTRACIÓN · FECHA $current')),
          findsOneWidget);
      expect(inPage(find.text('Club en turno: ${clubName(turnoId)}')),
          findsOneWidget);
    });

    for (final profile in ['visitante', 'jugador', 'suscriptor']) {
      testWidgets('$profile: sin "Panel del turno" en Más', (tester) async {
        if (profile == 'visitante') {
          SharedPreferences.setMockInitialValues(
              {'session_kind': 'visitor', 'session_club': 'bo'});
        } else {
          account(profile);
        }
        phone(tester, tall);
        await pumpFull(tester);
        await openMas(tester);
        expect(find.text('Panel del turno'), findsNothing);
      });
    }
  });

  group('series, avance y tarjetas', () {
    testWidgets('abre en la primera serie con papeletas pendientes',
        (tester) async {
      account('turno');
      phone(tester, tall);
      await openTurnoPanel(tester);

      expect(TurnoPage.initialSerie(data)!.id, defaultSerie.id);
      expect(selectedSerie(tester), defaultSerie.name);
      // Los chips son las 10 series, en el orden de Partidos y Tabla.
      final chips =
          tester.widget<PillChips>(find.byKey(const ValueKey('turno-series')));
      expect(chips.options, [for (final s in data.series) s.name]);
      expect(chips.options, hasLength(10));
      final p = data.scoresheetProgress(current, defaultSerie.id);
      expect(inProgress('$p'), findsOneWidget);
    });

    testWidgets('Primera: "1 de 7", la barra y las 8 tarjetas en orden',
        (tester) async {
      account('turno');
      phone(tester, tall);
      await openTurnoPanel(tester);
      await selectSerie(tester, 'Primera');

      expect(selectedSerie(tester), 'Primera');
      expect(inProgress('1 de 7'), findsOneWidget);
      final bar = tester.widget<FractionallySizedBox>(
          find.byKey(const ValueKey('turno-avance-barra')));
      expect(bar.widthFactor, closeTo(1 / 7, 1e-9));

      final list = primera();
      expect(list, hasLength(8));
      double? lastY;
      for (final m in list) {
        expect(card(m), findsOneWidget, reason: m.id);
        expect(inCard(m, find.text(m.time)), findsOneWidget);
        expect(inCard(m, find.text(m.saturday ? 'SÁB' : 'DOM')),
            findsOneWidget);
        expect(inCard(m, find.text(clubName(m.homeId))), findsOneWidget);
        expect(inCard(m, find.text(clubName(m.awayId))), findsOneWidget);
        // En orden de día y hora (como Partidos).
        final y = tester.getTopLeft(card(m)).dy;
        if (lastY != null) expect(y, greaterThan(lastY), reason: m.id);
        lastY = y;
        // El club en turno descansa.
        expect(m.involves(turnoId), isFalse);
      }
    });

    testWidgets('etiquetas de estado: Enviada, Pendiente y Suspendido',
        (tester) async {
      account('turno');
      phone(tester, tall);
      await openTurnoPanel(tester);
      await selectSerie(tester, 'Primera');

      for (final m in primera()) {
        final label = switch (m.status) {
          MatchStatus.pendingValidation || MatchStatus.finished => 'Enviada',
          MatchStatus.pendingReport => 'Pendiente',
          MatchStatus.suspended => 'Suspendido',
          MatchStatus.scheduled => 'Programado',
        };
        expect(inCard(m, find.text(label)), findsOneWidget, reason: m.id);
      }
      expect(inPage(find.text('Enviada')), findsOneWidget);
      expect(inPage(find.text('Suspendido')), findsOneWidget);
      expect(inPage(find.text('Pendiente')), findsNWidgets(6));

      // Colores del mockup.
      BoxDecoration tagOf(Match m, String label) => tester
          .widget<Container>(find
              .ancestor(
                  of: inCard(m, find.text(label)),
                  matching: find.byType(Container))
              .first)
          .decoration! as BoxDecoration;
      const light = AppColors.light;
      expect(tagOf(sent, 'Enviada').color, light.blackCard);
      expect(tester.widget<Text>(inCard(sent, find.text('Enviada'))).style!.color,
          light.brand);
      final pendingTag = tagOf(pending, 'Pendiente');
      expect(pendingTag.color, light.surface);
      expect((pendingTag.border! as Border).top.color, light.text);
      expect((pendingTag.border! as Border).top.width, AppSizes.statusTagBorder);
      expect(tagOf(suspended, 'Suspendido').color, light.surfaceMuted);
    });

    testWidgets('cambiar de serie cambia la lista y el avance',
        (tester) async {
      account('turno');
      phone(tester, tall);
      await openTurnoPanel(tester);
      await selectSerie(tester, 'Segunda');

      final list = data.fixture(current, 'segunda');
      for (final m in list) {
        expect(card(m), findsOneWidget, reason: m.id);
      }
      for (final m in primera()) {
        expect(card(m), findsNothing, reason: m.id);
      }
      expect(inProgress('${data.scoresheetProgress(current, 'segunda')}'),
          findsOneWidget);
    });
  });

  group('perfiles', () {
    testWidgets('turno en turno: abre pendientes y enviadas; no suspendidos',
        (tester) async {
      account('turno');
      phone(tester, tall);
      await openTurnoPanel(tester);
      await selectSerie(tester, 'Primera');
      expect(find.byKey(const ValueKey('turno-fuera-de-turno')), findsNothing);

      await tapCard(tester, pending);
      expect(placeholder, findsOneWidget);
      expect(tester.widget<ComingSoon>(placeholder).key,
          ValueKey('papeleta-digital-${pending.id}'));
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tapCard(tester, sent);
      expect(tester.widget<ComingSoon>(placeholder).key,
          ValueKey('papeleta-digital-${sent.id}'));
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Suspendido: no se abre.
      await tapCard(tester, suspended);
      expect(placeholder, findsNothing);
      expect(page, findsOneWidget);
    });

    testWidgets('"Ver la app como" Turno actúa como el club en turno',
        (tester) async {
      account('suscriptor', extra: {'session_view': 'turno'});
      phone(tester, tall);
      await openTurnoPanel(tester);
      await selectSerie(tester, 'Primera');

      expect(inPage(find.text('PERFIL TURNO · FECHA $current')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('turno-fuera-de-turno')), findsNothing);
      await tapCard(tester, pending);
      expect(tester.widget<ComingSoon>(placeholder).key,
          ValueKey('papeleta-digital-${pending.id}'));
    });

    testWidgets('administrador: abre las enviadas, no las pendientes',
        (tester) async {
      account('admin');
      phone(tester, tall);
      await openTurnoPanel(tester);
      await selectSerie(tester, 'Primera');
      expect(find.byKey(const ValueKey('turno-fuera-de-turno')), findsNothing);

      await tapCard(tester, pending);
      expect(placeholder, findsNothing);
      await tapCard(tester, suspended);
      expect(placeholder, findsNothing);

      await tapCard(tester, sent);
      expect(tester.widget<ComingSoon>(placeholder).key,
          ValueKey('papeleta-digital-${sent.id}'));
    });

    testWidgets('lector de pantalla: el suspendido no es un botón',
        (tester) async {
      final handle = tester.ensureSemantics();
      account('turno');
      phone(tester, tall);
      await openTurnoPanel(tester);
      await selectSerie(tester, 'Primera');

      expect(tester.getSemantics(card(suspended)),
          isSemantics(isButton: false, hasTapAction: false));
      final susp = tester.getSemantics(card(suspended)).getSemanticsData();
      expect(susp.label, contains('Suspendido'));
      expect(susp.label, contains('No lleva papeleta'));

      expect(tester.getSemantics(card(pending)),
          isSemantics(isButton: true, hasTapAction: true));
      final open = tester.getSemantics(card(pending)).getSemanticsData();
      expect(open.label,
          contains('${clubName(pending.homeId)} contra ${clubName(pending.awayId)}'));
      expect(open.label, contains('Pendiente'));

      // El doble toque abre la papeleta.
      tester.semantics.tap(find.semantics.byPredicate((n) =>
          n.label == open.label &&
          n.getSemanticsData().hasAction(SemanticsAction.tap)));
      await tester.pumpAndSettle();
      expect(placeholder, findsOneWidget);
      handle.dispose();
    });
  });

  group('regla de acceso (ScoresheetAccess)', () {
    test('turno en turno edita con su club', () {
      final a = ScoresheetAccess.of(
          Session(account: user('turno'), clubId: turnoId), data);
      expect(a.role, ScoresheetRole.turno);
      expect(a.clubId, turnoId);
      expect(a.canEdit, isTrue);
      expect(a.outOfTurn, isFalse);
      expect(a.canOpen(data, pending), isTrue);
      expect(a.canOpen(data, sent), isTrue);
      expect(a.canOpen(data, suspended), isFalse);
      expect(a.canFill(data, sent), isFalse);
    });

    test('turno cuyo club no está en turno: solo lectura', () {
      final other = data.clubs.firstWhere((c) => c.id != turnoId).id;
      final account = UserAccount(
        rut: '1-9',
        password: 'x',
        name: 'Otro turno',
        profile: Profile.turno,
        clubId: other,
      );
      final a = ScoresheetAccess.of(Session(account: account), data);
      expect(a.role, ScoresheetRole.turno);
      expect(a.clubId, other);
      expect(a.canEdit, isFalse);
      expect(a.outOfTurn, isTrue);
      expect(a.canOpen(data, pending), isFalse);
      expect(a.canOpen(data, sent), isTrue);
    });

    test('"Ver como" Turno con otra cuenta actúa como el club en turno', () {
      for (final profile in ['suscriptor', 'jugador', 'admin']) {
        final a = ScoresheetAccess.of(
            Session(account: user(profile), viewAs: Profile.turno), data);
        expect(a.role, ScoresheetRole.turno, reason: profile);
        expect(a.clubId, turnoId, reason: profile);
        expect(a.canEdit, isTrue, reason: profile);
      }
    });

    test('administrador: solo lectura, también en "ver como"', () {
      for (final s in [
        Session(account: user('admin')),
        Session(account: user('turno'), viewAs: Profile.admin),
      ]) {
        final a = ScoresheetAccess.of(s, data);
        expect(a.role, ScoresheetRole.admin);
        expect(a.canEdit, isFalse);
        expect(a.outOfTurn, isFalse);
        expect(a.canOpen(data, sent), isTrue);
        expect(a.canOpen(data, pending), isFalse);
        expect(a.canOpen(data, suspended), isFalse);
      }
    });

    test('visitante, jugador y suscriptor no editan', () {
      for (final s in [
        const Session(clubId: 'bo'),
        const Session(),
        Session(account: user('jugador')),
        Session(account: user('suscriptor')),
        null,
      ]) {
        final a = ScoresheetAccess.of(s, data);
        expect(a.role, ScoresheetRole.none);
        expect(a.canEdit, isFalse);
        expect(a.canOpen(data, pending), isFalse);
      }
    });

    test('la fecha en carga sin turno asignado: nadie edita', () {
      final rounds = [
        for (final r in data.rounds)
          r.number == current
              ? Round(
                  number: r.number,
                  saturday: r.saturday,
                  sunday: r.sunday,
                  restingClubId: r.restingClubId,
                )
              : r,
      ];
      final noTurno = _variant(data, rounds: rounds);
      final a = ScoresheetAccess.of(
          Session(account: user('suscriptor'), viewAs: Profile.turno), noTurno);
      expect(a.clubId, isNull);
      expect(a.canEdit, isFalse);
    });

    test('lógica: serie inicial y etiquetas', () {
      expect(TurnoPage.initialSerie(data), defaultSerie);
      // Sin pendientes: la primera.
      final noPending = _variant(data, matches: [
        for (final m in data.matches)
          if (m.status != MatchStatus.pendingReport) m,
      ]);
      expect(TurnoPage.initialSerie(noPending), data.series.first);
      expect(TurnoPage.statusLabel(MatchStatus.finished), 'Enviada');
      expect(TurnoPage.statusLabel(MatchStatus.pendingValidation), 'Enviada');
      expect(TurnoPage.statusLabel(MatchStatus.pendingReport), 'Pendiente');
      expect(TurnoPage.statusLabel(MatchStatus.suspended), 'Suspendido');
    });
  });

  group('actualización tras enviar', () {
    testWidgets('al volver de la papeleta se ve "Enviada" y el avance sube',
        (tester) async {
      account('turno');
      phone(tester, tall);
      final repo = await openTurnoPanel(tester);
      await selectSerie(tester, 'Primera');
      expect(inProgress('1 de 7'), findsOneWidget);

      // Abre la papeleta (marcador temporal) y se envía mientras está abierta.
      await tapCard(tester, pending);
      expect(placeholder, findsOneWidget);
      await tester.runAsync(() => repo.submitScoresheet(sampleSheet(pending)));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(inCard(pending, find.text('Enviada')), findsOneWidget);
      expect(inCard(pending, find.text('Pendiente')), findsNothing);
      expect(inProgress('2 de 7'), findsOneWidget);
      expect(selectedSerie(tester), 'Primera');
      final bar = tester.widget<FractionallySizedBox>(
          find.byKey(const ValueKey('turno-avance-barra')));
      expect(bar.widthFactor, closeTo(2 / 7, 1e-9));
    });

    testWidgets('Partidos también toma el partido nuevo', (tester) async {
      account('turno');
      phone(tester, tall);
      final repo = await pumpFull(tester);
      await tester.tap(find.descendant(
          of: find.byType(AppBottomNav), matching: find.text('Partidos')));
      await tester.pumpAndSettle();
      // A la fecha en carga, en Primera (la serie del turno).
      await tester.tap(find.bySemanticsLabel('Fecha anterior'));
      await tester.pumpAndSettle();
      expect(find.text('Fecha $current'), findsOneWidget);

      await tester.runAsync(() => repo.submitScoresheet(sampleSheet(pending)));
      await tester.pumpAndSettle();

      final partidos = find.byType(PartidosPage);
      final cardFinder = find.ancestor(
        of: find.descendant(
            of: partidos, matching: find.text(clubName(pending.homeId))),
        matching: find.byWidgetPredicate((w) =>
            w is Semantics &&
            (w.properties.label?.contains(' contra ') ?? false)),
      );
      await tester.ensureVisible(cardFinder);
      await tester.pumpAndSettle();
      await tester.tap(cardFinder);
      await tester.pumpAndSettle();
      final detail = tester.widget<PartidoPage>(find.byType(PartidoPage));
      expect(detail.match.id, pending.id);
      expect(detail.match.status, MatchStatus.pendingValidation);
    });
  });

  group('carga, error y vacío', () {
    Future<void> pumpPage(
      WidgetTester tester,
      FixtureRequest onFixture, {
      LeagueData? leagueData,
      String profile = 'turno',
    }) async {
      SharedPreferences.setMockInitialValues({});
      final d = leagueData ?? data;
      final session = SessionController();
      final acc = testAccount(profile);
      // La sesión queda puesta al instante; el guardado termina después.
      unawaited(session.login(d, acc['rut'] as String, acc['clave'] as String));
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: SessionScope(
            controller: session,
            child: LeagueScope(
              data: d,
              repository: _TestRepository(d, onFixture),
              child: const TurnoPage(),
            ),
          ),
        ),
      );
    }

    final pendingRequests = <(int, String, Completer<List<Match>>)>[];
    Future<List<Match>> slow(int round, String serieId) {
      final c = Completer<List<Match>>();
      pendingRequests.add((round, serieId, c));
      return c.future;
    }

    void answer(int index) {
      final (round, serieId, c) = pendingRequests[index];
      c.complete(data.fixture(round, serieId));
    }

    setUp(pendingRequests.clear);
    final skeleton = find.byType(Skeleton);

    testWidgets('esqueleto mientras llega el fixture', (tester) async {
      phone(tester, tall);
      await pumpPage(tester, slow);
      await tester.pump();

      expect(skeleton, findsOneWidget);
      // La cabecera, los chips y el aviso ya se ven.
      expect(find.text(TurnoPage.title), findsOneWidget);
      expect(find.byKey(const ValueKey('turno-series')), findsOneWidget);
      expect(find.text(TurnoPage.offlineNotice), findsOneWidget);
      expect(pendingRequests.single.$1, current);
      expect(pendingRequests.single.$2, defaultSerie.id);

      answer(0);
      await tester.pumpAndSettle();
      expect(skeleton, findsNothing);
      for (final m in data.fixture(current, defaultSerie.id)) {
        expect(card(m), findsOneWidget, reason: m.id);
      }
    });

    testWidgets('descarta la respuesta vieja al cambiar de serie',
        (tester) async {
      phone(tester, tall);
      await pumpPage(tester, slow);
      await tester.pump();
      await selectSerieQuick(tester, 'Primera');
      expect(pendingRequests.map((p) => p.$2), [defaultSerie.id, 'primera']);

      answer(0);
      await tester.pump();
      expect(skeleton, findsOneWidget);
      answer(1);
      await tester.pumpAndSettle();
      for (final m in primera()) {
        expect(card(m), findsOneWidget, reason: m.id);
      }
    });

    testWidgets('si falla, avisa y permite reintentar', (tester) async {
      phone(tester, tall);
      var calls = 0;
      await pumpPage(tester, (r, s) {
        calls++;
        return calls == 1
            ? Future<List<Match>>.error(Exception('sin conexión'))
            : SynchronousFuture(data.fixture(r, s));
      });
      await tester.pumpAndSettle();

      expect(find.text(TurnoPage.loadError), findsOneWidget);
      expect(find.byType(Skeleton), findsNothing);

      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text(TurnoPage.loadError), findsNothing);
      expect(calls, 2);
      for (final m in data.fixture(current, defaultSerie.id)) {
        expect(card(m), findsOneWidget, reason: m.id);
      }
    });

    testWidgets('un error al pedir también se avisa', (tester) async {
      phone(tester);
      await pumpPage(tester, (r, s) => throw StateError('sin repositorio'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text(TurnoPage.loadError), findsOneWidget);
    });

    testWidgets('serie sin partidos', (tester) async {
      phone(tester);
      await pumpPage(tester, (r, s) => SynchronousFuture(const []));
      await tester.pumpAndSettle();
      expect(find.text(TurnoPage.emptyTitle), findsOneWidget);
      expect(find.text(TurnoPage.emptyBody(defaultSerie, current)),
          findsOneWidget);
      expect(find.text(TurnoPage.offlineNotice), findsOneWidget);
    });

    testWidgets('turno cuyo club no está en turno: aviso y solo lectura',
        (tester) async {
      // La fecha en carga con otro club en turno (hoy no pasa en los datos).
      final other = data.clubs.firstWhere((c) => c.id != turnoId).id;
      final rounds = [
        for (final r in data.rounds)
          r.number == current
              ? Round(
                  number: r.number,
                  saturday: r.saturday,
                  sunday: r.sunday,
                  restingClubId: other,
                  turnoClubId: other,
                )
              : r,
      ];
      final variant = _variant(data, rounds: rounds);
      phone(tester, tall);
      await pumpPage(tester, (r, s) => SynchronousFuture(variant.fixture(r, s)),
          leagueData: variant);
      await tester.pumpAndSettle();

      expect(find.text('PERFIL TURNO · FECHA $current'), findsOneWidget);
      expect(find.text('Club en turno: ${clubName(other)}'), findsOneWidget);
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('turno-fuera-de-turno')),
              matching: find.text(TurnoPage.outOfTurnNotice(current))),
          findsOneWidget);

      await selectSerieQuick(tester, 'Primera');
      await tester.pumpAndSettle();
      await tapCard(tester, pending);
      expect(placeholder, findsNothing);
      await tapCard(tester, sent);
      expect(placeholder, findsOneWidget);
    });
  });

  group('tamaños y modo oscuro', () {
    for (final size in const [Size(320, 640), Size(1280, 800)]) {
      testWidgets('sin desbordes a ${size.width.toInt()} px', (tester) async {
        account('turno');
        phone(tester, size);
        await openTurnoPanel(tester);
        expect(tester.takeException(), isNull);
        await selectSerie(tester, 'Primera');
        await tester.drag(page, const Offset(0, -3000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        if (size.width > 640) {
          expect(tester.getSize(card(pending)).width,
              lessThanOrEqualTo(TurnoPage.maxContentWidth));
        }
      });
    }

    for (final width in const [320.0, 390.0]) {
      testWidgets('letra 1,5 a ${width.toInt()} px sin desbordes',
          (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        account('turno');
        phone(tester, Size(width, 2400));
        await openTurnoPanel(tester);
        await selectSerie(tester, 'Primera');
        expect(tester.takeException(), isNull);
        for (final m in primera()) {
          expect(card(m), findsOneWidget, reason: m.id);
          // La etiqueta queda dentro de su tarjeta.
          final tag = tester.getRect(inCard(
              m, find.text(TurnoPage.statusLabel(m.status))));
          final box = tester.getRect(card(m));
          expect(tag.right, lessThanOrEqualTo(box.right), reason: m.id);
          expect(tag.left, greaterThan(box.left), reason: m.id);
        }
      });
    }

    testWidgets('modo oscuro sin errores', (tester) async {
      account('turno', extra: {'appearance': 'dark'});
      phone(tester, tall);
      await openTurnoPanel(tester);
      await selectSerie(tester, 'Primera');

      final context = tester.element(find.text(TurnoPage.title));
      expect(Theme.of(context).brightness, Brightness.dark);
      expect(tester.takeException(), isNull);

      // "Enviada" usa la tarjeta negra oscura, con su borde.
      final tag = tester
          .widget<Container>(find
              .ancestor(
                  of: inCard(sent, find.text('Enviada')),
                  matching: find.byType(Container))
              .first)
          .decoration! as BoxDecoration;
      expect(tag.color, AppColors.dark.blackCard);
      expect((tag.border! as Border).top.color, AppColors.dark.blackCardBorder);
    });
  });
}

/// Toca un chip de serie sin esperar a que todo se asiente (con un
/// repositorio lento, el esqueleto anima sin parar).
Future<void> selectSerieQuick(WidgetTester tester, String name) async {
  final chip = find.descendant(
      of: find.byKey(const ValueKey('turno-series')),
      matching: find.text(name));
  await tester.ensureVisible(chip);
  await tester.tap(chip);
  await tester.pump();
}

LeagueData _variant(LeagueData data,
        {List<Round>? rounds, List<Match>? matches}) =>
    LeagueData(
      season: data.season,
      validatedRounds: data.validatedRounds,
      currentRound: data.currentRound,
      series: data.series,
      clubs: data.clubs,
      rounds: rounds ?? data.rounds,
      matches: matches ?? data.matches,
      players: data.players,
      news: data.news,
      documents: data.documents,
      users: data.users,
      benefits: data.benefits,
    );

typedef FixtureRequest = Future<List<Match>> Function(int round, String serieId);

/// Repositorio de prueba: los datos dados y un fixture a pedido.
class _TestRepository with NoScoresheets implements LeagueRepository {
  final LeagueData data;
  final FixtureRequest onFixture;

  _TestRepository(this.data, this.onFixture);

  @override
  Future<LeagueData> load() => SynchronousFuture(data);

  @override
  Future<List<Match>> fixture(int round, String serieId) =>
      onFixture(round, serieId);

  @override
  Future<List<StandingRow>> standings(String serieId) =>
      SynchronousFuture(data.standings(serieId));

  @override
  Future<List<NewsItem>> news([NewsType? type]) =>
      SynchronousFuture(data.newsOf(type));
}
