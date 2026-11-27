import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/core/session.dart';
import 'package:anfa_chiguayante/core/theme.dart';
import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/league_repository.dart';
import 'package:anfa_chiguayante/data/league_scope.dart';
import 'package:anfa_chiguayante/features/papeleta/papeleta_draft.dart';
import 'package:anfa_chiguayante/features/papeleta/papeleta_page.dart';
import 'package:anfa_chiguayante/features/papeleta/papeleta_parts.dart';
import 'package:anfa_chiguayante/features/turno/turno_page.dart';
import 'package:anfa_chiguayante/main.dart';
import 'package:anfa_chiguayante/shared/app_bottom_nav.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Etapa 4: papeleta digital (mockup "Papeleta").
void main() {
  final data = LeagueData.fromJson(
    jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  final current = data.currentRound;
  final turnoId = data.round(current)!.turnoClubId!;
  String clubName(String id) => data.club(id)!.name;
  List<Match> primera() => data.fixture(current, 'primera');

  final pending =
      primera().firstWhere((m) => m.status == MatchStatus.pendingReport);
  // La "por validar" del archivo de muestra (p1441).
  final sent = primera()
      .firstWhere((m) => m.status == MatchStatus.pendingValidation);
  final suspended =
      primera().firstWhere((m) => m.status == MatchStatus.suspended);
  final validated = data
      .matchesOf(round: data.validatedRounds, serieId: 'primera')
      .firstWhere((m) => m.status == MatchStatus.finished);
  final homeName = clubName(pending.homeId);
  final awayName = clubName(pending.awayId);
  final homeRoster = data.roster(pending.homeId, 'primera');
  final awayRoster = data.roster(pending.awayId, 'primera');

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

  final page = find.byType(PapeletaPage);
  Finder inPage(Finder f) => find.descendant(of: page, matching: f);
  Finder byKey(String key) => find.byKey(ValueKey(key));
  Finder inKey(String key, Finder f) =>
      find.descendant(of: byKey(key), matching: f);
  Finder row(String playerId) => byKey('papeleta-jugador-$playerId');
  Finder rowButton(String playerId, String label) => find.descendant(
      of: row(playerId), matching: find.bySemanticsLabel(label));
  Finder sendButton() => byKey('papeleta-enviar');
  Finder card(Match m) => find.byKey(ValueKey('papeleta-${m.id}'));

  String headerScore(WidgetTester tester) =>
      tester.widget<Text>(byKey('papeleta-cabecera-marcador')).data!;
  String presentCount(WidgetTester tester) =>
      tester.widget<Text>(byKey('papeleta-presentes')).data!;

  /// La app completa con [repo] (o el de muestra), esperando la carga.
  Future<T> pumpFull<T extends SampleLeagueRepository>(
      WidgetTester tester, T repo) async {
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

  Future<void> openPanel(WidgetTester tester) async {
    await openMas(tester);
    await tester.tap(find.text('Panel del turno'));
    await tester.pumpAndSettle();
    final chip = find.descendant(
        of: find.byKey(const ValueKey('turno-series')),
        matching: find.text('Primera'));
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
  }

  Future<void> openCard(WidgetTester tester, Match m) async {
    await tester.ensureVisible(card(m));
    await tester.pumpAndSettle();
    await tester.tap(card(m), warnIfMissed: false);
    await tester.pumpAndSettle();
  }

  /// Más → "Panel del turno" → Primera → la tarjeta de [m].
  Future<T> openScoresheet<T extends SampleLeagueRepository>(
      WidgetTester tester, Match m, T repo) async {
    await pumpFull(tester, repo);
    await openPanel(tester);
    await openCard(tester, m);
    expect(page, findsOneWidget);
    return repo;
  }

  Future<void> tapVisible(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel(PapeletaPage.backLabel));
    await tester.pumpAndSettle();
  }

  /// Toca "Enviar papeleta" y, si [confirm] no es `null`, responde la
  /// confirmación.
  Future<void> send(WidgetTester tester, {bool? confirm = true}) async {
    await tester.tap(sendButton());
    await tester.pumpAndSettle();
    expect(byKey('papeleta-confirmacion'), findsOneWidget);
    if (confirm == null) return;
    await tester.tap(inKey(
        'papeleta-confirmacion',
        find.text(confirm
            ? PapeletaPage.confirmSend
            : PapeletaPage.confirmCancel)));
    await tester.pumpAndSettle();
  }

  /// Solo la papeleta, con la sesión de [profile] (y "ver como"). Con
  /// [pushed], abierta sobre otra pantalla (para ver que se cierra).
  Future<SessionController> pumpDirect(
    WidgetTester tester,
    String matchId, {
    String profile = 'turno',
    Profile? viewAs,
    LeagueData? leagueData,
    bool pushed = false,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final d = leagueData ?? data;
    final session = SessionController();
    // La sesión queda puesta al instante; el guardado termina después.
    if (profile.startsWith('visitante')) {
      unawaited(session.enterAsVisitor(
          profile == 'visitante-con-club' ? pending.homeId : null));
    } else {
      final acc = testAccount(profile);
      unawaited(
          session.login(d, acc['rut'] as String, acc['clave'] as String));
    }
    if (viewAs != null) unawaited(session.viewAs(viewAs));
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        theme: buildAppTheme(),
        builder: (context, child) => SessionScope(
          controller: session,
          child: LeagueScope(
            data: d,
            repository: _TestRepository(d),
            child: child!,
          ),
        ),
        home: pushed
            ? const Scaffold(body: Text('debajo'))
            : PapeletaPage(matchId: matchId),
      ),
    );
    if (pushed) {
      unawaited(navigator.currentState!.push(MaterialPageRoute<void>(
          builder: (_) => PapeletaPage(matchId: matchId))));
    }
    await tester.pumpAndSettle();
    return session;
  }

  const tall = Size(390, 2400);

  group('cabecera y contenido', () {
    testWidgets('como el mockup, a pantalla completa y sin barra inferior',
        (tester) async {
      account('turno');
      phone(tester, tall);
      await openScoresheet(tester, pending, SampleLeagueRepository(DiskBundle()));

      expect(find.byType(AppBottomNav), findsNothing);
      expect(find.byType(TurnoPage), findsNothing);
      expect(inPage(find.text('Papeleta digital · Fecha $current')),
          findsOneWidget);
      final header = byKey('papeleta-cabecera-partido');
      expect(find.descendant(of: header, matching: find.text(homeName)),
          findsOneWidget);
      expect(find.descendant(of: header, matching: find.text(awayName)),
          findsOneWidget);
      expect(headerScore(tester), '0 – 0');
      final day = pending.saturday
          ? data.round(current)!.saturday
          : data.round(current)!.sunday;
      final weekday = pending.saturday ? 'Sáb' : 'Dom';
      expect(PapeletaPage.dateLine(data, pending),
          startsWith('$weekday ${day.day} '));
      expect(PapeletaPage.dateLine(data, pending), endsWith(' · ${pending.time}'));
      expect(
          find.descendant(
              of: header,
              matching: find.text(PapeletaPage.dateLine(data, pending))),
          findsOneWidget);

      expect(inPage(find.text('MARCADOR FINAL')), findsOneWidget);
      expect(inKey('papeleta-arbitro', find.text('ÁRBITRO')), findsOneWidget);
      expect(inKey('papeleta-arbitro', find.text(pending.referee!)),
          findsOneWidget);
      expect(inKey('papeleta-turno', find.text('TURNO')), findsOneWidget);
      expect(inKey('papeleta-turno', find.text(clubName(turnoId))),
          findsOneWidget);

      expect(inPage(find.text('Alineación y tarjetas')), findsOneWidget);
      expect(presentCount(tester),
          '${homeRoster.length} de ${homeRoster.length} presentes');
      for (final head in ['ASIST.', 'GOLES', 'AMAR.', 'ROJA']) {
        expect(inKey('papeleta-jugadores', find.text(head)), findsOneWidget);
      }
      expect(inKey('papeleta-equipos', find.text(homeName)), findsOneWidget);
      expect(inKey('papeleta-equipos', find.text(awayName)), findsOneWidget);

      // Todo el plantel del local, por número, todos presentes.
      final rows = tester
          .widgetList(find.byWidgetPredicate((w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>)
                  .value
                  .startsWith('papeleta-jugador-')))
          .map((w) => (w.key! as ValueKey<String>)
              .value
              .substring('papeleta-jugador-'.length))
          .toList();
      expect(rows, [for (final r in homeRoster) r.player.id]);
      for (final r in homeRoster) {
        expect(find.descendant(of: row(r.player.id), matching: find.text(r.player.name)),
            findsOneWidget);
        expect(find.descendant(of: row(r.player.id), matching: find.text('${r.player.number}')),
            findsOneWidget);
        expect(tester.getSemantics(rowButton(r.player.id, 'Asistencia')),
            isSemantics(isToggled: true, hasToggledState: true, isButton: true));
      }

      expect(inPage(find.text(PapeletaPage.reportTitle)), findsOneWidget);
      expect(inPage(find.text(PapeletaPage.reportHint)), findsOneWidget);
      expect(inKey('papeleta-enviar', find.text('Enviar papeleta')),
          findsOneWidget);
      expect(byKey('papeleta-avisos'), findsNothing);
      expect(byKey('papeleta-enviada'), findsNothing);
    });

    testWidgets('sin árbitro: "Sin registro"', (tester) async {
      final noReferee = [
        for (final m in data.matches)
          m.id == pending.id ? _withoutReferee(m) : m,
      ];
      phone(tester, tall);
      await pumpDirect(tester, pending.id,
          leagueData: _variant(data, matches: noReferee));
      expect(inKey('papeleta-arbitro', find.text('Sin registro')),
          findsOneWidget);
    });
  });

  group('llenar', () {
    testWidgets('marcador final con − y +, mínimo 0', (tester) async {
      account('turno');
      phone(tester, tall);
      await openScoresheet(tester, pending, SampleLeagueRepository(DiskBundle()));

      final minusHome = find.bySemanticsLabel('Quitar gol a $homeName');
      final plusHome = find.bySemanticsLabel('Sumar gol a $homeName');
      final plusAway = find.bySemanticsLabel('Sumar gol a $awayName');
      // En 0, "−" está deshabilitado y no baja.
      expect(tester.getSemantics(minusHome),
          isSemantics(isButton: true, hasEnabledState: true, isEnabled: false));
      await tester.tap(minusHome);
      await tester.pumpAndSettle();
      expect(headerScore(tester), '0 – 0');

      await tester.tap(plusHome);
      await tester.tap(plusHome);
      await tester.pumpAndSettle();
      expect(headerScore(tester), '2 – 0');
      expect(inKey('papeleta-marcador-local', find.text('2')), findsOneWidget);
      expect(inKey('papeleta-marcador-visita', find.text('0')), findsOneWidget);

      await tester.tap(minusHome);
      await tester.tap(plusAway);
      await tester.pumpAndSettle();
      expect(headerScore(tester), '1 – 1');
      expect(inKey('papeleta-marcador-local', find.text('1')), findsOneWidget);
      expect(inKey('papeleta-marcador-visita', find.text('1')), findsOneWidget);
    });

    testWidgets('asistencia, goles cíclicos, tarjetas y pestañas',
        (tester) async {
      account('turno');
      phone(tester, tall);
      await openScoresheet(tester, pending, SampleLeagueRepository(DiskBundle()));
      final id = homeRoster[2].player.id;
      final total = homeRoster.length;

      // Goles: uno por toque y vuelve a 0 después de 3.
      final goal = rowButton(id, 'Sumar gol');
      for (final expected in ['1', '2', '3', '0', '1']) {
        await tester.tap(goal);
        await tester.pumpAndSettle();
        expect(tester.getSemantics(goal).getSemanticsData().value, expected);
        expect(find.descendant(of: goal, matching: find.text(expected)),
            findsOneWidget);
      }

      // Amarilla y roja se marcan y desmarcan.
      final yellow = rowButton(id, 'Tarjeta amarilla');
      final red = rowButton(id, 'Tarjeta roja');
      await tester.tap(yellow);
      await tester.pumpAndSettle();
      expect(tester.getSemantics(yellow),
          isSemantics(isToggled: true, hasToggledState: true, isButton: true));
      await tester.tap(red);
      await tester.pumpAndSettle();
      expect(tester.getSemantics(red),
          isSemantics(isToggled: true, hasToggledState: true, isButton: true));
      await tester.tap(yellow);
      await tester.pumpAndSettle();
      expect(tester.getSemantics(yellow),
          isSemantics(isToggled: false, hasToggledState: true, isButton: true));

      // Ausente: atenuado, sin goles ni tarjetas y con esos botones
      // desactivados.
      await tester.tap(rowButton(id, 'Asistencia'));
      await tester.pumpAndSettle();
      expect(presentCount(tester), '${total - 1} de $total presentes');
      final opacity = tester.widget<Opacity>(find
          .descendant(of: row(id), matching: find.byType(Opacity))
          .first);
      expect(opacity.opacity, AppOpacity.absent);
      // La atenuación incluye el separador de arriba de la fila.
      expect(
          find.descendant(
              of: find.descendant(of: row(id), matching: find.byType(Opacity)).first,
              matching: find.byWidgetPredicate((w) =>
                  w is DecoratedBox &&
                  w.decoration is BoxDecoration &&
                  (w.decoration as BoxDecoration).border is Border &&
                  ((w.decoration as BoxDecoration).border! as Border).bottom ==
                      BorderSide.none &&
                  ((w.decoration as BoxDecoration).border! as Border).top.width ==
                      AppSizes.cardBorder)),
          findsOneWidget);
      expect(tester.getSemantics(goal).getSemanticsData().value, '0');
      expect(tester.getSemantics(red),
          isSemantics(isToggled: false, hasToggledState: true));
      for (final label in ['Sumar gol', 'Tarjeta amarilla', 'Tarjeta roja']) {
        expect(tester.getSemantics(rowButton(id, label)),
            isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
            reason: label);
      }
      await tester.tap(goal);
      await tester.pumpAndSettle();
      expect(tester.getSemantics(goal).getSemanticsData().value, '0');

      // De vuelta presente.
      await tester.tap(rowButton(id, 'Asistencia'));
      await tester.pumpAndSettle();
      expect(presentCount(tester), '$total de $total presentes');

      // La pestaña de la visita muestra su plantel y su conteo.
      await tester.tap(inKey('papeleta-equipos', find.text(awayName)));
      await tester.pumpAndSettle();
      expect(row(id), findsNothing);
      expect(row(awayRoster.first.player.id), findsOneWidget);
      expect(presentCount(tester),
          '${awayRoster.length} de ${awayRoster.length} presentes');
    });

    testWidgets('informe arbitral', (tester) async {
      account('turno');
      phone(tester, tall);
      await openScoresheet(tester, pending, SampleLeagueRepository(DiskBundle()));
      await tester.enterText(
          byKey('papeleta-informe-campo'), 'Expulsión por juego brusco.');
      await tester.pumpAndSettle();
      expect(inKey('papeleta-informe', find.text('Expulsión por juego brusco.')),
          findsOneWidget);
    });

    testWidgets('avisa si los goles no suman el marcador, sin bloquear',
        (tester) async {
      account('turno');
      phone(tester, tall);
      await openScoresheet(tester, pending, SampleLeagueRepository(DiskBundle()));
      await tester.tap(find.bySemanticsLabel('Sumar gol a $homeName'));
      await tester.pumpAndSettle();

      final warning = 'Los goles de $homeName suman 0; el marcador dice 1.';
      expect(inKey('papeleta-avisos', find.text(warning)), findsOneWidget);
      // Arriba del botón.
      expect(tester.getRect(byKey('papeleta-avisos')).bottom,
          lessThanOrEqualTo(tester.getRect(sendButton()).top));
      expect(tester.widget<FilledButton>(sendButton()).onPressed, isNotNull);

      // Se repite en la confirmación.
      await send(tester, confirm: null);
      expect(inKey('papeleta-confirmacion', find.text(warning)), findsOneWidget);
      expect(
          tester.widget<Text>(byKey('papeleta-confirmacion-marcador')).data,
          '$homeName 1 – 0 $awayName');
      await tester.tap(find.text(PapeletaPage.confirmCancel));
      await tester.pumpAndSettle();

      // Con el gol anotado al jugador, el aviso desaparece.
      await tester.tap(rowButton(homeRoster.first.player.id, 'Sumar gol'));
      await tester.pumpAndSettle();
      expect(byKey('papeleta-avisos'), findsNothing);
    });
  });

  group('enviar', () {
    testWidgets('cancelar no envía; enviar envía una sola vez y queda en '
        'solo lectura', (tester) async {
      account('turno');
      phone(tester, tall);
      final repo = await openScoresheet(
          tester, pending, _CountingRepository(DiskBundle()));
      await tester.tap(find.bySemanticsLabel('Sumar gol a $homeName'));
      await tester.tap(rowButton(homeRoster.first.player.id, 'Sumar gol'));
      await tester.tap(rowButton(homeRoster[1].player.id, 'Tarjeta amarilla'));
      await tester.tap(rowButton(homeRoster.last.player.id, 'Asistencia'));
      await tester.enterText(byKey('papeleta-informe-campo'), 'Sin novedades.');
      await tester.pumpAndSettle();

      await send(tester, confirm: false);
      expect(repo.calls, 0);
      expect(byKey('papeleta-confirmacion'), findsNothing);
      expect(sendButton(), findsOneWidget);

      await send(tester);
      expect(repo.calls, 1);
      expect(tester.takeException(), isNull);

      // Barra negra y solo lectura con lo enviado.
      expect(inKey('papeleta-enviada', find.text('Papeleta enviada')),
          findsOneWidget);
      expect(
          inKey('papeleta-enviada',
              find.text('Queda pendiente de validación de la directiva')),
          findsOneWidget);
      expect(sendButton(), findsNothing);
      expect(find.bySemanticsLabel('Sumar gol a $homeName'), findsNothing);
      expect(headerScore(tester), '1 – 0');
      expect(presentCount(tester),
          '${homeRoster.length - 1} de ${homeRoster.length} presentes');
      expect(inKey('papeleta-informe', find.text('Sin novedades.')),
          findsOneWidget);

      final sheet = repo.latest.value!.scoresheet(pending.id)!;
      expect(sheet.homeGoals, 1);
      expect(sheet.lineOf(homeRoster.first.player.id)!.goals, 1);
      expect(sheet.lineOf(homeRoster[1].player.id)!.yellow, isTrue);
      expect(sheet.lineOf(homeRoster.last.player.id)!.present, isFalse);
      expect(sheet.report, 'Sin novedades.');
      expect(repo.latest.value!.match(pending.id)!.status,
          MatchStatus.pendingValidation);
    });

    testWidgets('estado de envío: deshabilitado con indicador, y se retoma '
        'al volver a abrirla', (tester) async {
      SampleLeagueRepository.overrideSendingTimeForTesting(
          const Duration(seconds: 2));
      account('turno');
      phone(tester, tall);
      final repo = await openScoresheet(
          tester, pending, _CountingRepository(DiskBundle()));
      await tester.tap(find.bySemanticsLabel('Sumar gol a $awayName'));
      await tester.pumpAndSettle();

      await tester.tap(sendButton());
      await tester.pumpAndSettle();
      await tester.tap(find.text(PapeletaPage.confirmSend));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(inKey('papeleta-enviar', find.text(PapeletaPage.sending)),
          findsOneWidget);
      expect(tester.widget<FilledButton>(sendButton()).onPressed, isNull);
      expect(
          find.descendant(
              of: sendButton(),
              matching: find.byType(CircularProgressIndicator)),
          findsOneWidget);
      // Los controles quedan deshabilitados.
      expect(tester.getSemantics(find.bySemanticsLabel('Sumar gol a $awayName')),
          isSemantics(isButton: true, hasEnabledState: true, isEnabled: false));
      await tester.tap(sendButton(), warnIfMissed: false);
      await tester.pump();
      expect(byKey('papeleta-confirmacion'), findsNothing);

      // Sale y vuelve mientras se envía: retoma el estado.
      await tester.tap(find.bySemanticsLabel(PapeletaPage.backLabel));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(page, findsNothing);
      await tester.tap(card(pending), warnIfMissed: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(page, findsOneWidget);
      expect(inKey('papeleta-enviar', find.text(PapeletaPage.sending)),
          findsOneWidget);
      expect(headerScore(tester), '0 – 1');

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(repo.calls, 1);
      expect(byKey('papeleta-enviada'), findsOneWidget);
      expect(headerScore(tester), '0 – 1');
    });

    testWidgets('si el repositorio rechaza, muestra su mensaje y deja '
        'reintentar', (tester) async {
      account('turno');
      phone(tester, tall);
      final repo = await openScoresheet(
          tester, pending, _CountingRepository(DiskBundle(), firstFailure: _FirstFailure.reject));
      await tester.tap(find.bySemanticsLabel('Sumar gol a $homeName'));
      await tester.pumpAndSettle();

      await send(tester);
      expect(repo.calls, 1);
      expect(tester.widget<Text>(byKey('papeleta-error')).data,
          _CountingRepository.rejection);
      expect(byKey('papeleta-enviada'), findsNothing);
      // Lo llenado sigue ahí.
      expect(headerScore(tester), '1 – 0');
      expect(tester.widget<FilledButton>(sendButton()).onPressed, isNotNull);

      await send(tester);
      expect(repo.calls, 2);
      expect(byKey('papeleta-error'), findsNothing);
      expect(byKey('papeleta-enviada'), findsOneWidget);
    });

    for (final failure in const [_FirstFailure.error, _FirstFailure.throwNow]) {
      testWidgets('falla sin mensaje propio (${failure.name}): aviso genérico '
          'y reintento', (tester) async {
        account('turno');
        phone(tester, tall);
        final repo = await openScoresheet(tester, pending,
            _CountingRepository(DiskBundle(), firstFailure: failure));
        await send(tester);
        expect(repo.calls, 1);
        expect(tester.widget<Text>(byKey('papeleta-error')).data,
            PapeletaPage.sendError);
        expect(PapeletaPage.sendError,
            'No pudimos enviar la papeleta. Inténtalo de nuevo.');
        expect(tester.widget<FilledButton>(sendButton()).onPressed, isNotNull);
        expect(tester.takeException(), isNull);

        await send(tester);
        expect(repo.calls, 2);
        expect(byKey('papeleta-error'), findsNothing);
        expect(byKey('papeleta-enviada'), findsOneWidget);
      });
    }

    testWidgets('si falla mientras se está fuera, el aviso se ve al volver',
        (tester) async {
      account('turno');
      phone(tester, tall);
      final repo = await openScoresheet(tester, pending,
          _CountingRepository(DiskBundle(),
              firstFailure: _FirstFailure.rejectLater));
      await tester.tap(find.bySemanticsLabel('Sumar gol a $homeName'));
      await tester.pumpAndSettle();
      await tester.tap(sendButton());
      await tester.pumpAndSettle();
      await tester.tap(find.text(PapeletaPage.confirmSend));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(inKey('papeleta-enviar', find.text(PapeletaPage.sending)),
          findsOneWidget);

      // Sale mientras se envía; el envío falla estando en la lista.
      await tester.tap(find.bySemanticsLabel(PapeletaPage.backLabel));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(page, findsNothing);
      await tester.pump(_CountingRepository.lateDelay);
      expect(
          find.descendant(of: card(pending), matching: find.text('Pendiente')),
          findsOneWidget);

      await openCard(tester, pending);
      expect(tester.widget<Text>(byKey('papeleta-error')).data,
          _CountingRepository.rejection);
      expect(headerScore(tester), '1 – 0');
      expect(tester.widget<FilledButton>(sendButton()).onPressed, isNotNull);

      // Reintentar limpia el aviso.
      await send(tester);
      expect(repo.calls, 2);
      expect(byKey('papeleta-error'), findsNothing);
      expect(byKey('papeleta-enviada'), findsOneWidget);
    });

    testWidgets('lo enviado lleva el plantel de cada lado; un ausente de la '
        'visita va sin goles ni tarjetas', (tester) async {
      account('turno');
      phone(tester, tall);
      final repo = await openScoresheet(
          tester, pending, SampleLeagueRepository(DiskBundle()));
      await tester.tap(inKey('papeleta-equipos', find.text(awayName)));
      await tester.pumpAndSettle();
      final absent = awayRoster[1].player.id;
      final scorer = awayRoster[4].player.id;
      await tester.tap(rowButton(absent, 'Sumar gol'));
      await tester.tap(rowButton(absent, 'Tarjeta amarilla'));
      await tester.tap(rowButton(absent, 'Tarjeta roja'));
      await tester.tap(rowButton(absent, 'Asistencia'));
      await tester.tap(rowButton(scorer, 'Sumar gol'));
      await tester.tap(rowButton(scorer, 'Tarjeta roja'));
      await tester.tap(find.bySemanticsLabel('Sumar gol a $awayName'));
      await tester.pumpAndSettle();
      await send(tester);

      final sheet = repo.latest.value!.scoresheet(pending.id)!;
      expect([for (final l in sheet.home) l.playerId],
          [for (final r in homeRoster) r.player.id]);
      expect([for (final l in sheet.away) l.playerId],
          [for (final r in awayRoster) r.player.id]);
      final absentLine = sheet.away.firstWhere((l) => l.playerId == absent);
      expect(absentLine.present, isFalse);
      expect(absentLine.goals, 0);
      expect(absentLine.yellow, isFalse);
      expect(absentLine.red, isFalse);
      final scorerLine = sheet.away.firstWhere((l) => l.playerId == scorer);
      expect(scorerLine.goals, 1);
      expect(scorerLine.red, isTrue);
      expect(sheet.awayGoals, 1);
      expect(sheet.homePresent.length, homeRoster.length);
      expect(sheet.awayPresent.length, awayRoster.length - 1);
    });

    testWidgets('la barra "Papeleta enviada" se anuncia solo al enviar en '
        'la pantalla', (tester) async {
      account('turno');
      phone(tester, tall);
      await openScoresheet(tester, pending, SampleLeagueRepository(DiskBundle()));
      await send(tester);
      expect(tester.widget<SentBar>(find.byType(SentBar)).announce, isTrue);

      // Abierta ya enviada: no se anuncia.
      await tester.tap(byKey('papeleta-volver'));
      await tester.pumpAndSettle();
      await openCard(tester, pending);
      expect(tester.widget<SentBar>(find.byType(SentBar)).announce, isFalse);
    });

    testWidgets('"Volver" regresa a la lista con "Enviada", el avance y Más '
        'activa', (tester) async {
      account('turno');
      phone(tester, tall);
      await openScoresheet(tester, pending, SampleLeagueRepository(DiskBundle()));
      await send(tester);

      await tester.tap(byKey('papeleta-volver'));
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      expect(find.byType(TurnoPage), findsOneWidget);
      expect(
          find.descendant(of: card(pending), matching: find.text('Enviada')),
          findsOneWidget);
      final progress = data.scoresheetProgress(current, 'primera');
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('turno-avance')),
              matching: find.text('${progress.sent + 1} de ${progress.total}')),
          findsOneWidget);
      expect(tester.widget<AppBottomNav>(find.byType(AppBottomNav)).selectedIndex,
          4);

      // Volver a abrirla: solo lectura.
      await openCard(tester, pending);
      expect(byKey('papeleta-enviada'), findsOneWidget);
      expect(sendButton(), findsNothing);
    });
  });

  group('solo lectura', () {
    testWidgets('la por validar (p1441): datos de la papeleta, sin botones',
        (tester) async {
      final handle = tester.ensureSemantics();
      account('turno');
      phone(tester, tall);
      await openScoresheet(tester, sent, SampleLeagueRepository(DiskBundle()));
      final sheet = data.scoresheet(sent.id)!;

      expect(sent.id, 'p1441');
      expect(headerScore(tester), '${sheet.homeGoals} – ${sheet.awayGoals}');
      expect(inKey('papeleta-enviada', find.text('Papeleta enviada')),
          findsOneWidget);
      expect(sendButton(), findsNothing);
      expect(find.bySemanticsLabel(
              'Quitar gol a ${clubName(sent.homeId)}'),
          findsNothing);
      expect(find.bySemanticsLabel('Asistencia'), findsNothing);
      expect(find.bySemanticsLabel('Sumar gol'), findsNothing);
      expect(byKey('papeleta-informe-campo'), findsNothing);
      expect(inKey('papeleta-informe', find.text(PapeletaPage.noReport)),
          findsOneWidget);
      expect(presentCount(tester),
          '${sheet.homePresent.length} de ${sheet.home.length} presentes');

      // Cada fila se anuncia con una etiqueta, sin botones.
      final absent = sheet.home.firstWhere((l) => !l.present);
      final absentPlayer = data.player(absent.playerId)!;
      final absentLabel =
          '${absentPlayer.number}, ${absentPlayer.name}, ausente';
      expect(
          find.descendant(
              of: row(absent.playerId),
              matching: find.bySemanticsLabel(absentLabel)),
          findsOneWidget);
      expect(tester.getSemantics(find.bySemanticsLabel(absentLabel)),
          isSemantics(isButton: false, hasTapAction: false));

      // Visita: los goles y la amarilla de p1441.
      await tester.tap(
          inKey('papeleta-equipos', find.text(clubName(sent.awayId))));
      await tester.pumpAndSettle();
      final scorer = sheet.away.firstWhere((l) => l.goals > 0 && l.yellow);
      final p = data.player(scorer.playerId)!;
      expect(
          find.descendant(
              of: row(scorer.playerId),
              matching: find.bySemanticsLabel(
                  '${p.number}, ${p.name}, presente, 1 gol, tarjeta amarilla')),
          findsOneWidget);
      handle.dispose();
    });

    testWidgets('administrador: abre la enviada en solo lectura',
        (tester) async {
      account('admin');
      phone(tester, tall);
      await openScoresheet(tester, sent, SampleLeagueRepository(DiskBundle()));
      expect(byKey('papeleta-enviada'), findsOneWidget);
      expect(sendButton(), findsNothing);
    });

    testWidgets('validada, para el administrador: "Papeleta validada"',
        (tester) async {
      phone(tester, tall);
      await pumpDirect(tester, validated.id, profile: 'admin');
      expect(inKey('papeleta-enviada', find.text(PapeletaPage.validatedTitle)),
          findsOneWidget);
      expect(inKey('papeleta-enviada', find.text(PapeletaPage.validatedBody)),
          findsOneWidget);
      expect(headerScore(tester),
          '${validated.homeGoals} – ${validated.awayGoals}');
      expect(
          inPage(find.text('Papeleta digital · Fecha ${validated.round}')),
          findsOneWidget);
      expect(sendButton(), findsNothing);
    });

    testWidgets('administrador con una pendiente: aviso, sin formulario',
        (tester) async {
      phone(tester, tall);
      await pumpDirect(tester, pending.id, profile: 'admin');
      expect(inKey('papeleta-aviso', find.text(PapeletaPage.notSentNotice)),
          findsOneWidget);
      expect(sendButton(), findsNothing);
      expect(byKey('papeleta-alineacion'), findsNothing);
    });

    testWidgets('turno fuera de turno: pendiente sin formulario; enviada en '
        'solo lectura', (tester) async {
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
      await pumpDirect(tester, pending.id, leagueData: variant);
      expect(inKey('papeleta-aviso', find.text(PapeletaPage.notSentNotice)),
          findsOneWidget);
      expect(sendButton(), findsNothing);

      await pumpDirect(tester, sent.id, leagueData: variant);
      expect(byKey('papeleta-enviada'), findsOneWidget);
      expect(inKey('papeleta-turno', find.text(clubName(other))),
          findsOneWidget);
    });

    testWidgets('"Ver la app como" Turno puede llenar', (tester) async {
      account('suscriptor', extra: {'session_view': 'turno'});
      phone(tester, tall);
      await openScoresheet(tester, pending, SampleLeagueRepository(DiskBundle()));
      expect(sendButton(), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Sumar gol a $homeName'));
      await tester.pumpAndSettle();
      expect(headerScore(tester), '1 – 0');
      await send(tester);
      expect(byKey('papeleta-enviada'), findsOneWidget);
    });

    testWidgets('suspendido: aviso corto en vez del formulario',
        (tester) async {
      phone(tester, tall);
      await pumpDirect(tester, suspended.id);
      expect(inKey('papeleta-aviso', find.text(PapeletaPage.suspendedNotice)),
          findsOneWidget);
      expect(sendButton(), findsNothing);
      expect(byKey('papeleta-alineacion'), findsNothing);
      expect(byKey('papeleta-cabecera-marcador'), findsNothing);
      expect(inPage(find.text(clubName(suspended.homeId))), findsOneWidget);
    });

    testWidgets('partido que no existe', (tester) async {
      phone(tester, tall);
      await pumpDirect(tester, 'no-existe');
      expect(inKey('papeleta-aviso', find.text(PapeletaPage.notFound)),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('casos sin dibujo y sesión', () {
    testWidgets('partido programado: aviso', (tester) async {
      final scheduled =
          data.matches.firstWhere((m) => m.status == MatchStatus.scheduled);
      phone(tester, tall);
      await pumpDirect(tester, scheduled.id);
      expect(inKey('papeleta-aviso', find.text(PapeletaPage.scheduledNotice)),
          findsOneWidget);
      expect(PapeletaPage.scheduledNotice, 'Este partido aún no se juega.');
      expect(sendButton(), findsNothing);
    });

    testWidgets('club sin jugadores en la serie: "Sin jugadores inscritos"',
        (tester) async {
      final variant = _variant(data, players: [
        for (final p in data.players)
          if (!(p.clubId == pending.awayId && p.serieId == 'primera')) p,
      ]);
      phone(tester, tall);
      await pumpDirect(tester, pending.id, leagueData: variant);
      await tester.tap(inKey('papeleta-equipos', find.text(awayName)));
      await tester.pumpAndSettle();
      expect(
          inKey('papeleta-jugadores', find.text(PapeletaPage.emptyRoster)),
          findsOneWidget);
      expect(PapeletaPage.emptyRoster, 'Sin jugadores inscritos');
      expect(presentCount(tester), '0 de 0 presentes');
      expect(tester.takeException(), isNull);
    });

    testWidgets('fecha sin turno asignado: TURNO "Por asignar"',
        (tester) async {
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
      phone(tester, tall);
      await pumpDirect(tester, sent.id,
          leagueData: _variant(data, rounds: rounds));
      expect(inKey('papeleta-turno', find.text('Por asignar')), findsOneWidget);
      expect(PapeletaPage.noTurno, 'Por asignar');
    });

    testWidgets('si la sesión cambia de perfil toma el borrador nuevo; sin '
        'sesión se cierra', (tester) async {
      phone(tester, tall);
      final session = await pumpDirect(tester, pending.id,
          profile: 'suscriptor', viewAs: Profile.turno, pushed: true);
      await tester.tap(find.bySemanticsLabel('Sumar gol a $homeName'));
      await tester.pumpAndSettle();
      expect(headerScore(tester), '1 – 0');

      unawaited(session.viewAs(Profile.admin));
      await tester.pumpAndSettle();
      expect(inKey('papeleta-aviso', find.text(PapeletaPage.notSentNotice)),
          findsOneWidget);

      unawaited(session.viewAs(Profile.turno));
      await tester.pumpAndSettle();
      expect(headerScore(tester), '0 – 0');
      expect(sendButton(), findsOneWidget);

      unawaited(session.logout());
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      expect(find.text('debajo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('título y conteo por línea base; en dos líneas si no caben',
        (tester) async {
      // Ancho: caben en una línea (también con la letra de las pruebas).
      phone(tester, const Size(1280, 2400));
      await pumpDirect(tester, pending.id);
      Widget parent() => tester.widget(find
          .ancestor(
              of: byKey('papeleta-presentes'),
              matching: find.byWidgetPredicate((w) => w is Flex))
          .first);
      final row = parent() as Row;
      expect(row.crossAxisAlignment, CrossAxisAlignment.baseline);
      expect(row.textBaseline, TextBaseline.alphabetic);

      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      phone(tester, const Size(320, 2400));
      await tester.pumpAndSettle();
      expect(parent(), isA<Column>());
      final title = tester.getRect(
          inKey('papeleta-alineacion', find.text(PapeletaPage.lineupTitle)));
      expect(tester.getRect(byKey('papeleta-presentes')).top,
          greaterThanOrEqualTo(title.bottom));
      expect(tester.takeException(), isNull);
    });
  });

  group('otros perfiles', () {
    // No tienen "Panel del turno"; si de algún modo la abren, no llenan.
    for (final profile in const [
      'visitante-sin-club',
      'visitante-con-club',
      'jugador',
      'suscriptor',
    ]) {
      testWidgets('$profile: pendiente sin formulario; enviada en solo '
          'lectura', (tester) async {
        phone(tester, tall);
        await pumpDirect(tester, pending.id, profile: profile);
        expect(inKey('papeleta-aviso', find.text(PapeletaPage.notSentNotice)),
            findsOneWidget);
        expect(sendButton(), findsNothing);

        await pumpDirect(tester, sent.id, profile: profile);
        expect(byKey('papeleta-enviada'), findsOneWidget);
        expect(sendButton(), findsNothing);
        expect(find.bySemanticsLabel('Asistencia'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('borrador', () {
    testWidgets('sobrevive a salir y volver', (tester) async {
      account('turno');
      phone(tester, tall);
      await openScoresheet(tester, pending, SampleLeagueRepository(DiskBundle()));
      final id = homeRoster[3].player.id;
      await tester.tap(find.bySemanticsLabel('Sumar gol a $homeName'));
      await tester.tap(rowButton(id, 'Asistencia'));
      await tester.enterText(byKey('papeleta-informe-campo'), 'Borrador.');
      await tester.tap(inKey('papeleta-equipos', find.text(awayName)));
      await tester.pumpAndSettle();

      await back(tester);
      expect(find.byType(TurnoPage), findsOneWidget);
      // Salir sin enviar no pide confirmación ni cambia el estado.
      expect(byKey('papeleta-confirmacion'), findsNothing);
      expect(
          find.descendant(of: card(pending), matching: find.text('Pendiente')),
          findsOneWidget);

      await openCard(tester, pending);
      expect(headerScore(tester), '1 – 0');
      expect(inKey('papeleta-informe', find.text('Borrador.')), findsOneWidget);
      // Sigue en la pestaña de la visita.
      expect(row(awayRoster.first.player.id), findsOneWidget);
      await tester.tap(inKey('papeleta-equipos', find.text(homeName)));
      await tester.pumpAndSettle();
      expect(tester.getSemantics(rowButton(id, 'Asistencia')),
          isSemantics(isToggled: false, hasToggledState: true));
      expect(presentCount(tester),
          '${homeRoster.length - 1} de ${homeRoster.length} presentes');
    });

    testWidgets('se borra al cambiar de perfil en "Ver la app como"',
        (tester) async {
      account('suscriptor', extra: {'session_view': 'turno'});
      phone(tester, tall);
      await openScoresheet(tester, pending, SampleLeagueRepository(DiskBundle()));
      await tester.tap(find.bySemanticsLabel('Sumar gol a $homeName'));
      await tester.pumpAndSettle();
      await back(tester);

      await openMas(tester);
      await tester.tap(find.text('Administrador').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Turno').first);
      await tester.pumpAndSettle();
      await openPanel(tester);
      await openCard(tester, pending);
      expect(headerScore(tester), '0 – 0');
    });

    testWidgets('se borra al cerrar sesión', (tester) async {
      account('turno');
      phone(tester, tall);
      await openScoresheet(tester, pending, SampleLeagueRepository(DiskBundle()));
      await tester.tap(find.bySemanticsLabel('Sumar gol a $homeName'));
      await tester.pumpAndSettle();
      await back(tester);

      await openMas(tester);
      await tapVisible(tester, find.text('Cerrar sesión'));
      final acc = testAccount('turno');
      await tester.enterText(find.byType(TextField).at(0), acc['rut'] as String);
      await tester.enterText(find.byType(TextField).at(1), acc['clave'] as String);
      await tapVisible(tester, find.text('Iniciar sesión'));

      await openPanel(tester);
      await openCard(tester, pending);
      expect(headerScore(tester), '0 – 0');
    });

    test('la sesión descarta los borradores al entrar, salir y cambiar de '
        'perfil', () async {
      SharedPreferences.setMockInitialValues({});
      final session = SessionController();
      final acc = testAccount('suscriptor');
      await session.login(data, acc['rut'] as String, acc['clave'] as String);
      await session.viewAs(Profile.turno);

      final draft = ScoresheetDraft.of(session, pending.id)..homeGoals = 2;
      expect(ScoresheetDraft.of(session, pending.id), same(draft));
      await session.setClub(turnoId);
      expect(ScoresheetDraft.of(session, pending.id), same(draft));
      // Mismo perfil: se conserva.
      await session.viewAs(Profile.turno);
      expect(ScoresheetDraft.of(session, pending.id), same(draft));

      await session.viewAs(Profile.admin);
      expect(session.draft<ScoresheetDraft>(ScoresheetDraft.keyOf(pending.id)),
          isNull);

      ScoresheetDraft.of(session, pending.id);
      await session.logout();
      expect(session.draft<ScoresheetDraft>(ScoresheetDraft.keyOf(pending.id)),
          isNull);

      await session.login(data, acc['rut'] as String, acc['clave'] as String);
      ScoresheetDraft.of(session, pending.id);
      await session.login(data, acc['rut'] as String, acc['clave'] as String);
      expect(session.draft<ScoresheetDraft>(ScoresheetDraft.keyOf(pending.id)),
          isNull);
    });

    test('ausente: sin goles ni tarjetas en lo que se envía', () {
      final draft = ScoresheetDraft(pending.id);
      final id = homeRoster.first.player.id;
      draft.line(id)
        ..addGoal()
        ..yellow = true
        ..togglePresent();
      final line = draft.toScoresheet(
          home: [id], away: const []).lineOf(id)!;
      expect(line.present, isFalse);
      expect(line.goals, 0);
      expect(line.yellow, isFalse);
    });
  });

  group('lector de pantalla', () {
    testWidgets('etiquetas del mockup', (tester) async {
      final handle = tester.ensureSemantics();
      account('turno');
      phone(tester, tall);
      await openScoresheet(tester, pending, SampleLeagueRepository(DiskBundle()));
      final id = homeRoster.first.player.id;

      expect(tester.getSemantics(find.bySemanticsLabel(PapeletaPage.backLabel)),
          isSemantics(isButton: true, hasTapAction: true));
      for (final label in [
        'Quitar gol a $homeName',
        'Sumar gol a $homeName',
        'Quitar gol a $awayName',
        'Sumar gol a $awayName',
      ]) {
        expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
      }
      for (final label in [
        'Asistencia',
        'Sumar gol',
        'Tarjeta amarilla',
        'Tarjeta roja',
      ]) {
        expect(tester.getSemantics(rowButton(id, label)),
            isSemantics(isButton: true, hasTapAction: true),
            reason: label);
      }

      // El doble toque suma un gol.
      tester.semantics.tap(find.semantics.byPredicate((n) =>
          n.label == 'Sumar gol a $homeName' &&
          n.getSemanticsData().hasAction(SemanticsAction.tap)));
      await tester.pumpAndSettle();
      expect(headerScore(tester), '1 – 0');
      handle.dispose();
    });
  });

  group('tamaños y modo oscuro', () {
    for (final size in const [Size(320, 568), Size(1280, 800)]) {
      testWidgets('sin desbordes a ${size.width.toInt()} px', (tester) async {
        account('turno');
        phone(tester, size);
        await openScoresheet(
            tester, pending, SampleLeagueRepository(DiskBundle()));
        expect(tester.takeException(), isNull);
        await tester.tap(find.bySemanticsLabel('Sumar gol a $homeName'));
        await tester.pumpAndSettle();
        expect(byKey('papeleta-avisos'), findsOneWidget);
        await tester.drag(find.byType(ListView).last, const Offset(0, -4000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Los botones de cada fila quedan dentro de la tabla.
        final table = tester.getRect(byKey('papeleta-jugadores'));
        final last = homeRoster.last.player.id;
        final red = tester.getRect(rowButton(last, 'Tarjeta roja'));
        expect(red.right, lessThanOrEqualTo(table.right));
        expect(tester.getRect(row(last)).left, greaterThanOrEqualTo(table.left));

        if (size.width > 640) {
          expect(table.width, lessThanOrEqualTo(PapeletaPage.maxContentWidth));
        }
      });
    }

    for (final width in const [320.0, 390.0]) {
      testWidgets('letra 1,5 a ${width.toInt()} px sin desbordes',
          (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        account('turno');
        phone(tester, Size(width, 3200));
        await openScoresheet(
            tester, pending, SampleLeagueRepository(DiskBundle()));
        await tester.tap(find.bySemanticsLabel('Sumar gol a $homeName'));
        await tester.tap(find.bySemanticsLabel('Sumar gol a $awayName'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final table = tester.getRect(byKey('papeleta-jugadores'));
        for (final r in homeRoster) {
          final red = tester.getRect(rowButton(r.player.id, 'Tarjeta roja'));
          expect(red.right, lessThanOrEqualTo(table.right), reason: r.player.id);
        }

        await send(tester);
        expect(byKey('papeleta-enviada'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('modo oscuro sin errores', (tester) async {
      account('turno', extra: {'appearance': 'dark'});
      phone(tester, tall);
      await openScoresheet(tester, pending, SampleLeagueRepository(DiskBundle()));
      final context = tester.element(byKey('papeleta-alineacion'));
      expect(Theme.of(context).brightness, Brightness.dark);
      expect(tester.takeException(), isNull);

      // Asistencia: la tarjeta negra del tema oscuro, con su borde.
      final presence = tester.widget<Material>(find
          .descendant(
              of: rowButton(homeRoster.first.player.id, 'Asistencia'),
              matching: find.byType(Material))
          .first);
      expect(presence.color, AppColors.dark.blackCard);
      expect((presence.shape! as RoundedRectangleBorder).side.color,
          AppColors.dark.blackCardBorder);

      await send(tester);
      final bar = tester.widget<Container>(byKey('papeleta-enviada'));
      expect((bar.decoration! as BoxDecoration).color, AppColors.dark.blackCard);
      expect(tester.takeException(), isNull);
    });
  });
}

Match _withoutReferee(Match m) => Match(
      id: m.id,
      round: m.round,
      serieId: m.serieId,
      homeId: m.homeId,
      awayId: m.awayId,
      saturday: m.saturday,
      time: m.time,
      field: m.field,
      status: m.status,
      homeGoals: m.homeGoals,
      awayGoals: m.awayGoals,
      homeLineup: m.homeLineup,
      awayLineup: m.awayLineup,
      events: m.events,
    );

LeagueData _variant(LeagueData data,
        {List<Round>? rounds, List<Match>? matches, List<Player>? players}) =>
    LeagueData(
      season: data.season,
      validatedRounds: data.validatedRounds,
      currentRound: data.currentRound,
      series: data.series,
      clubs: data.clubs,
      rounds: rounds ?? data.rounds,
      matches: matches ?? data.matches,
      players: players ?? data.players,
      news: data.news,
      documents: data.documents,
      users: data.users,
      benefits: data.benefits,
    );

/// Cómo falla el primer envío de [_CountingRepository].
enum _FirstFailure {
  none,

  /// Rechazo con mensaje propio ([ScoresheetRejected]).
  reject,

  /// Otro error (sin mensaje para mostrar).
  error,

  /// Lanza al pedir el envío, antes de devolver el futuro.
  throwNow,

  /// Rechazo con mensaje después de [_CountingRepository.lateDelay].
  rejectLater,
}

/// Repositorio de muestra que cuenta los envíos y, si se pide, hace fallar
/// el primero.
class _CountingRepository extends SampleLeagueRepository {
  final _FirstFailure firstFailure;
  int calls = 0;

  static const String rejection = 'No se pudo enviar (prueba).';
  static const Duration lateDelay = Duration(seconds: 1);

  _CountingRepository(super.bundle, {this.firstFailure = _FirstFailure.none});

  @override
  Future<void> submitScoresheet(Scoresheet sheet) {
    calls++;
    if (calls == 1) {
      switch (firstFailure) {
        case _FirstFailure.none:
          break;
        case _FirstFailure.reject:
          return Future.error(const ScoresheetRejected(rejection));
        case _FirstFailure.error:
          return Future.error(StateError('sin conexión'));
        case _FirstFailure.throwNow:
          throw StateError('sin conexión');
        case _FirstFailure.rejectLater:
          return Future<void>.delayed(
              lateDelay, () => throw const ScoresheetRejected(rejection));
      }
    }
    return super.submitScoresheet(sheet);
  }
}

/// Repositorio de prueba con datos fijos (sin envíos).
class _TestRepository with NoScoresheets implements LeagueRepository {
  final LeagueData data;

  _TestRepository(this.data);

  @override
  Future<LeagueData> load() => SynchronousFuture(data);

  @override
  Future<List<Match>> fixture(int round, String serieId) =>
      SynchronousFuture(data.fixture(round, serieId));

  @override
  Future<List<StandingRow>> standings(String serieId) =>
      SynchronousFuture(data.standings(serieId));

  @override
  Future<List<NewsItem>> news([NewsType? type]) =>
      SynchronousFuture(data.newsOf(type));
}
