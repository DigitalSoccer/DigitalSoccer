import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/core/business_rules.dart';
import 'package:anfa_chiguayante/core/session.dart';
import 'package:anfa_chiguayante/core/theme.dart';
import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/league_repository.dart';
import 'package:anfa_chiguayante/data/league_scope.dart';
import 'package:anfa_chiguayante/features/admin/admin_page.dart';
import 'package:anfa_chiguayante/features/club/club_page.dart';
import 'package:anfa_chiguayante/features/equipos/equipos_page.dart';
import 'package:anfa_chiguayante/features/mas/mas_page.dart';
import 'package:anfa_chiguayante/features/papeleta/papeleta_page.dart';
import 'package:anfa_chiguayante/features/partido/partido_page.dart';
import 'package:anfa_chiguayante/features/partidos/partidos_page.dart';
import 'package:anfa_chiguayante/features/tabla/tabla_page.dart';
import 'package:anfa_chiguayante/features/turno/turno_page.dart';
import 'package:anfa_chiguayante/main.dart';
import 'package:anfa_chiguayante/shared/app_bottom_nav.dart';
import 'package:anfa_chiguayante/shared/pill_chips.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Etapa 5: "Panel de la liga" (mockup "Admin").
void main() {
  Map<String, dynamic> readJson() =>
      jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
          as Map<String, dynamic>;
  final data = LeagueData.fromJson(readJson());
  final current = data.currentRound;

  // La papeleta por validar del archivo: Leinenweber 0–3 Jackson (Primera).
  const fromFile = 'p1441';
  final pending = data
      .fixture(current, 'primera')
      .firstWhere((m) => m.status == MatchStatus.pendingReport);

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
            playerId: home[i].id,
            present: i < 11,
            goals: i == 8 ? 2 : 0,
          ),
      ],
      away: [
        for (var i = 0; i < away.length; i++)
          ScoresheetLine(
            playerId: away[i].id,
            present: i < 11,
            goals: i == 9 ? 1 : 0,
          ),
      ],
    );
  }

  Map<String, Object> account(String profile) => {
    'session_kind': 'account',
    'session_rut': testAccount(profile)['rut'] as String,
  };

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SampleLeagueRepository.overrideSendingTimeForTesting(Duration.zero);
  });
  tearDown(() => SampleLeagueRepository.overrideSendingTimeForTesting(null));

  final page = find.byType(AdminPage);
  Finder inPage(Finder f) => find.descendant(of: page, matching: f);
  Finder row(String id) => find.byKey(ValueKey('admin-papeleta-$id'));
  Finder inRow(String id, Finder f) =>
      find.descendant(of: row(id), matching: f);
  Finder stat(String key) => find.byKey(ValueKey('admin-$key'));
  Finder inStat(String key, String text) =>
      find.descendant(of: stat(key), matching: find.text(text));
  Finder inSnackBar(Finder f) =>
      find.descendant(of: find.byType(SnackBar), matching: f);
  final adminEntry = find.text('Panel de administración');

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

  /// La app completa con [repo] (o el de muestra), esperando la carga.
  Future<T> pumpFull<T extends LeagueRepository>(
    WidgetTester tester, [
    T? repo,
  ]) async {
    final r = repo ?? SampleLeagueRepository(DiskBundle()) as T;
    await tester.runAsync(() async {
      await tester.pumpWidget(LigaSurApp(repository: r));
    });
    await settleAsync(tester);
    return r;
  }

  Future<void> tapNav(WidgetTester tester, String tab) async {
    await tester.tap(
      find.descendant(of: find.byType(AppBottomNav), matching: find.text(tab)),
    );
    await tester.pumpAndSettle();
  }

  /// Más → "Panel de administración".
  Future<void> openPanel(WidgetTester tester) async {
    await tapNav(tester, 'Más');
    await tester.tap(adminEntry);
    await tester.pumpAndSettle();
    expect(page, findsOneWidget);
  }

  /// La app con la cuenta [profile] y el panel abierto.
  Future<T> pumpPanel<T extends LeagueRepository>(
    WidgetTester tester, {
    String profile = 'admin',
    Map<String, Object> extra = const {},
    T? repo,
  }) async {
    SharedPreferences.setMockInitialValues({...account(profile), ...extra});
    final r = await pumpFull<T>(tester, repo);
    await openPanel(tester);
    return r;
  }

  Future<void> tapInRow(WidgetTester tester, String id, String text) async {
    final f = inRow(id, find.text(text));
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
  }

  LeagueData dataOf(WidgetTester tester) =>
      LeagueScope.of(tester.element(find.byType(AppBottomNav)));

  int points(WidgetTester tester, String serieId, String clubId) => dataOf(
    tester,
  ).standings(serieId).firstWhere((r) => r.club.id == clubId).points;

  // Pantalla alta: todo el panel queda construido.
  const tall = Size(390, 2200);

  group('entrada', () {
    testWidgets('administrador: Más → "Panel de administración" abre el '
        'panel dentro de Más', (tester) async {
      phone(tester, tall);
      await pumpPanel(tester);

      // La barra sigue a la vista, con Más activa.
      final nav = tester.widget<AppBottomNav>(find.byType(AppBottomNav));
      expect(nav.items[nav.selectedIndex].label, 'Más');
      expect(inPage(find.text(AdminPage.title)), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Volver'));
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      expect(find.byType(MasPage), findsOneWidget);
    });

    testWidgets('"Ver la app como → Administrador" también entra',
        (tester) async {
      phone(tester, tall);
      SharedPreferences.setMockInitialValues(account('suscriptor'));
      await pumpFull<SampleLeagueRepository>(tester);
      await tapNav(tester, 'Más');
      expect(adminEntry, findsNothing);

      await tester.tap(find.text('Administrador'));
      await tester.pumpAndSettle();
      await tester.tap(adminEntry);
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);
      expect(inRow(fromFile, find.text(AdminPage.validate)), findsOneWidget);
    });

    final others = <String, Map<String, Object> Function()>{
      'visitante sin club': () => {'session_kind': 'visitor'},
      'visitante con club': () => {
        'session_kind': 'visitor',
        'session_club': 'bo',
      },
      'jugador': () => account('jugador'),
      'suscriptor': () => account('suscriptor'),
      'turno': () => account('turno'),
    };
    for (final MapEntry(key: name, value: prefs) in others.entries) {
      testWidgets('$name: sin "Panel de administración" en Más',
          (tester) async {
        phone(tester, tall);
        SharedPreferences.setMockInitialValues(prefs());
        await pumpFull<SampleLeagueRepository>(tester);
        await tapNav(tester, 'Más');
        expect(find.byType(MasPage), findsOneWidget);
        expect(adminEntry, findsNothing);
      });
    }

    testWidgets('sin ser administrador: aviso corto y sin acciones',
        (tester) async {
      phone(tester, tall);
      final session = SessionController();
      final acc = testAccount('suscriptor');
      unawaited(
        session.login(data, acc['rut'] as String, acc['clave'] as String),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: SessionScope(
            controller: session,
            child: LeagueScope(
              data: data,
              repository: SampleLeagueRepository(DiskBundle()),
              child: const AdminPage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(AdminPage.title), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('admin-sin-acceso')),
          matching: find.text(AdminPage.notAdmin),
        ),
        findsOneWidget,
      );
      expect(stat('por-validar'), findsNothing);
      expect(find.text(AdminPage.validate), findsNothing);
      expect(find.text(AdminPage.review), findsNothing);
      expect(find.text(AdminPage.managementTitle), findsNothing);
    });
  });

  group('cabecera y contenido', () {
    testWidgets('cabecera del mockup con las cifras de los datos',
        (tester) async {
      phone(tester, tall);
      await pumpPanel(tester);

      expect(inPage(find.text(AdminPage.eyebrow)), findsOneWidget);
      expect(
        AdminPage.eyebrow,
        'ADMINISTRACIÓN · SUPERVISIÓN DE LA ASOCIACIÓN',
      );
      expect(inStat('clubes', '17'), findsOneWidget);
      expect(inStat('clubes', 'Clubes'), findsOneWidget);
      // Las series de los datos (10), no las 8 del mockup.
      expect(data.series, hasLength(10));
      expect(inStat('series', '10'), findsOneWidget);
      expect(inStat('series', 'Series'), findsOneWidget);
      expect(inStat('por-validar', '1'), findsOneWidget);
      expect(inStat('por-validar', 'Por validar'), findsOneWidget);

      // "Por validar" va en la caja amarilla.
      final box = tester.widget<Container>(
        find.descendant(of: stat('por-validar'), matching: find.byType(Container)).first,
      );
      expect((box.decoration! as BoxDecoration).color, AppColors.light.brand);
    });

    testWidgets('papeletas de la fecha en carga: Leinenweber – Jackson',
        (tester) async {
      phone(tester, tall);
      await pumpPanel(tester);

      expect(
        inPage(find.text('Papeletas de la fecha $current')),
        findsOneWidget,
      );
      expect(inRow(fromFile, find.text('Leinenweber – Jackson')),
          findsOneWidget);
      expect(inRow(fromFile, find.text('0 – 3')), findsOneWidget);
      expect(
        inRow(
          fromFile,
          find.text('Primera · Enviada por el turno · Dom 8 nov · 16:30'),
        ),
        findsOneWidget,
      );
      expect(inRow(fromFile, find.text(AdminPage.review)), findsOneWidget);
      expect(inRow(fromFile, find.text(AdminPage.validate)), findsOneWidget);
      // Solo las enviadas de la fecha (hoy, una).
      expect(
        find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('admin-papeleta-'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('inscripciones pendientes y fechas sin turno', (tester) async {
      phone(tester, tall);
      await pumpPanel(tester);

      final inscriptions = find.byKey(const ValueKey('admin-inscripciones'));
      expect(
        find.descendant(
          of: inscriptions,
          matching: find.text(AdminPage.inscriptionsTitle),
        ),
        findsOneWidget,
      );
      expect(data.clubsWithPendingInscription, isNotEmpty);
      for (final club in data.clubsWithPendingInscription) {
        final r = find.byKey(ValueKey('admin-inscripcion-${club.id}'));
        expect(find.descendant(of: r, matching: find.text(club.name)),
            findsOneWidget);
        expect(
          find.descendant(
            of: r,
            matching: find.text(r'Inscripción inicial $50.000 pendiente'),
          ),
          findsOneWidget,
        );
        expect(find.descendant(of: r, matching: find.text(club.initials)),
            findsOneWidget);
      }

      final noTurno = find.byKey(const ValueKey('admin-sin-turno'));
      expect(
        find.descendant(of: noTurno, matching: find.text('Fechas sin turno')),
        findsOneWidget,
      );
      expect([for (final r in data.roundsWithoutTurno) r.number],
          [31, 32, 33, 34]);
      final first = find.byKey(const ValueKey('admin-fecha-31'));
      expect(find.descendant(of: first, matching: find.text('Fecha 31')),
          findsOneWidget);
      expect(
        find.descendant(
          of: first,
          matching: find.text('Sáb 16 ene · Dom 17 ene'),
        ),
        findsOneWidget,
      );
      for (final n in [32, 33, 34]) {
        expect(find.byKey(ValueKey('admin-fecha-$n')), findsOneWidget);
      }

      // Orden: Papeletas, Inscripciones pendientes, Fechas sin turno,
      // Gestión.
      double top(String key) => tester.getTopLeft(find.byKey(ValueKey(key))).dy;
      expect(top('admin-papeletas'), lessThan(top('admin-inscripciones')));
      expect(top('admin-inscripciones'), lessThan(top('admin-sin-turno')));
      expect(top('admin-sin-turno'), lessThan(top('admin-gestion')));
    });

    testWidgets('Gestión: las 6 tarjetas del mockup avisan "Próximamente"',
        (tester) async {
      phone(tester, tall);
      await pumpPanel(tester);

      const expected = [
        ('Usuarios y perfiles', 'Administrador, turno y suscriptor'),
        ('Clubes e inscripciones', r'Inscripción inicial $50.000'),
        ('Fixture y turnos', 'Fechas, canchas y club en turno'),
        ('Noticias y anuncios', 'Publicar afiches y avisos'),
        ('Reglamento', 'Subir y actualizar documentos'),
        ('Suscripciones', 'Jugadores suscritos y publicidad'),
      ];
      expect(
        AdminPage.tiles[1].$3,
        'Inscripción inicial ${formatClp(BusinessRules.clubInscription)}',
      );
      for (var i = 0; i < expected.length; i++) {
        final tile = find.byKey(ValueKey('admin-gestion-$i'));
        final (title, sub) = expected[i];
        expect(find.descendant(of: tile, matching: find.text(title)),
            findsOneWidget);
        expect(find.descendant(of: tile, matching: find.text(sub)),
            findsOneWidget);
      }
      // Dos columnas.
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('admin-gestion-0'))).dy,
        tester.getTopLeft(find.byKey(const ValueKey('admin-gestion-1'))).dy,
      );

      for (var i = 0; i < expected.length; i++) {
        final tile = find.byKey(ValueKey('admin-gestion-$i'));
        await tester.ensureVisible(tile);
        await tester.pumpAndSettle();
        await tester.tap(tile);
        await tester.pump();
        expect(inSnackBar(find.text(AdminPage.comingSoon)), findsOneWidget,
            reason: expected[i].$1);
        // Sin pantalla nueva.
        expect(page, findsOneWidget);
        await tester.pumpAndSettle(const Duration(seconds: 5));
      }
    });

    testWidgets('sin papeletas, inscripciones pendientes ni fechas sin turno',
        (tester) async {
      final json = readJson();
      // Fecha en carga sin papeletas enviadas, clubes al día y todas las
      // fechas con turno.
      (json['meta'] as Map<String, dynamic>)['fechaEnCarga'] = current + 1;
      for (final c in (json['clubes'] as List).cast<Map<String, dynamic>>()) {
        c['inscripcion'] = 'al-dia';
      }
      for (final r in (json['fechas'] as List).cast<Map<String, dynamic>>()) {
        r['turno'] ??= r['libre'];
      }
      final variant = LeagueData.fromJson(json);
      expect(variant.scoresheetsForReview(current + 1), isEmpty);

      phone(tester, tall);
      final session = SessionController();
      final acc = testAccount('admin');
      unawaited(
        session.login(variant, acc['rut'] as String, acc['clave'] as String),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: SessionScope(
            controller: session,
            child: LeagueScope(
              data: variant,
              repository: SampleLeagueRepository(DiskBundle()),
              child: const AdminPage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final slips = find.byKey(const ValueKey('admin-papeletas'));
      expect(
        find.descendant(
          of: slips,
          matching: find.text('Papeletas de la fecha ${current + 1}'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: slips,
          matching: find.text(AdminPage.slipsEmptyTitle),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: slips,
          matching: find.text(AdminPage.slipsEmptyBody(current + 1)),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('admin-inscripciones')), findsNothing);
      expect(find.byKey(const ValueKey('admin-sin-turno')), findsNothing);
      expect(find.byKey(const ValueKey('admin-gestion')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('validar', () {
    testWidgets('validar p1441: "Validada", "Por validar" en 0 y la tabla de '
        'Primera cambia (Jackson 30 → 33), sin confirmación', (tester) async {
      phone(tester, tall);
      await pumpPanel(tester);
      expect(points(tester, 'primera', 'ja'), 30);

      await tapInRow(tester, fromFile, AdminPage.validate);
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(inRow(fromFile, find.text(AdminPage.validated)), findsOneWidget);
      expect(inRow(fromFile, find.text(AdminPage.validate)), findsNothing);
      expect(inStat('por-validar', '0'), findsOneWidget);
      // Sigue en la lista, en su lugar, y se puede revisar.
      expect(inRow(fromFile, find.text(AdminPage.review)), findsOneWidget);
      expect(points(tester, 'primera', 'ja'), 33);
      expect(dataOf(tester).match(fromFile)!.status, MatchStatus.finished);

      // "Validada" ya no se toca.
      await tester.tap(inRow(fromFile, find.text(AdminPage.validated)));
      await tester.pumpAndSettle();
      expect(inRow(fromFile, find.text(AdminPage.validated)), findsOneWidget);
      expect(dataOf(tester).match(fromFile)!.status, MatchStatus.finished);

      // En la pestaña Tabla, Primera: Jackson con 33.
      await tapNav(tester, 'Tabla');
      final tabla = find.byType(TablaPage);
      final chip = find.descendant(
        of: find.descendant(of: tabla, matching: find.byType(PillChips)),
        matching: find.text('Primera'),
      );
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();
      final jackson = find.descendant(
        of: tabla,
        matching: find.byKey(const ValueKey('tabla-ja')),
      );
      final texts = [
        for (final t in tester.widgetList<Text>(
          find.descendant(of: jackson, matching: find.byType(Text)),
        ))
          t.data,
      ];
      expect(texts.last, '33');
    });

    testWidgets('"Revisar" abre la papeleta en solo lectura; tras validar '
        'dice "Papeleta validada"', (tester) async {
      phone(tester, tall);
      await pumpPanel(tester);

      await tapInRow(tester, fromFile, AdminPage.review);
      await tester.pumpAndSettle();
      final sheet = find.byType(PapeletaPage);
      expect(sheet, findsOneWidget);
      expect(tester.widget<PapeletaPage>(sheet).matchId, fromFile);
      expect(find.text(PapeletaPage.sentTitle), findsOneWidget);
      expect(find.text(PapeletaPage.sendLabel), findsNothing);

      await tester.tap(find.bySemanticsLabel(PapeletaPage.backLabel));
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(page, findsOneWidget);

      await tapInRow(tester, fromFile, AdminPage.validate);
      await tester.pumpAndSettle();
      await tapInRow(tester, fromFile, AdminPage.review);
      await tester.pumpAndSettle();
      expect(find.text(PapeletaPage.validatedTitle), findsOneWidget);
      expect(find.text(PapeletaPage.validatedBody), findsOneWidget);
      expect(find.text(PapeletaPage.sendLabel), findsNothing);
    });

    testWidgets('tras validar, la lista del turno sigue en "Enviada"',
        (tester) async {
      phone(tester, tall);
      await pumpPanel(tester);
      await tapInRow(tester, fromFile, AdminPage.validate);
      await tester.pumpAndSettle();

      await tapNav(tester, 'Más');
      await tester.tap(find.text('Panel del turno'));
      await tester.pumpAndSettle();
      final chip = find.descendant(
        of: find.byKey(const ValueKey('turno-series')),
        matching: find.text('Primera'),
      );
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(find.byType(TurnoPage), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('papeleta-$fromFile')),
          matching: find.text('Enviada'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('el detalle del equipo ya abierto y el del partido toman la '
        'validación', (tester) async {
      phone(tester, tall);
      SharedPreferences.setMockInitialValues(account('admin'));
      await pumpFull<SampleLeagueRepository>(tester);

      // Jackson abierto en Equipos antes de validar (Primera).
      await tapNav(tester, 'Equipos');
      await tester.tap(
        find.descendant(
          of: find.byType(EquiposPage),
          matching: find.text('Jackson'),
        ),
      );
      await tester.pumpAndSettle();
      final clubPoints = find.byKey(const ValueKey('club-puntos'));
      expect(find.descendant(of: clubPoints, matching: find.text('30')),
          findsOneWidget);

      await openPanel(tester);
      await tapInRow(tester, fromFile, AdminPage.validate);
      await tester.pumpAndSettle();

      await tapNav(tester, 'Equipos');
      expect(find.byType(ClubPage), findsOneWidget);
      expect(find.descendant(of: clubPoints, matching: find.text('33')),
          findsOneWidget);

      // Partidos, fecha en carga, Primera: el partido dice FINALIZADO.
      await tapNav(tester, 'Partidos');
      final partidos = find.byType(PartidosPage);
      while (find
          .descendant(of: partidos, matching: find.text('Fecha $current'))
          .evaluate()
          .isEmpty) {
        await tester.tap(find.bySemanticsLabel('Fecha anterior'));
        await tester.pumpAndSettle();
      }
      final card = find.ancestor(
        of: find.descendant(of: partidos, matching: find.text('Leinenweber')),
        matching: find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              (w.properties.label?.contains(' contra ') ?? false),
        ),
      );
      await tester.ensureVisible(card.first);
      await tester.pumpAndSettle();
      await tester.tap(card.first);
      await tester.pumpAndSettle();
      final detail = find.byType(PartidoPage);
      expect(tester.widget<PartidoPage>(detail).match.id, fromFile);
      expect(find.descendant(of: detail, matching: find.text('FINALIZADO')),
          findsOneWidget);
    });

    testWidgets('valida una papeleta enviada desde el teléfono',
        (tester) async {
      phone(tester, tall);
      final repo = await pumpPanel<SampleLeagueRepository>(tester);
      await tester.runAsync(() => repo.submitScoresheet(sampleSheet(pending)));
      await tester.pumpAndSettle();

      expect(inStat('por-validar', '2'), findsOneWidget);
      expect(inRow(pending.id, find.text('2 – 1')), findsOneWidget);
      expect(
        inRow(pending.id, find.text(AdminPage.validate)),
        findsOneWidget,
      );

      await tapInRow(tester, pending.id, AdminPage.validate);
      await tester.pumpAndSettle();
      expect(
        inRow(pending.id, find.text(AdminPage.validated)),
        findsOneWidget,
      );
      expect(inRow(fromFile, find.text(AdminPage.validate)), findsOneWidget);
      expect(inStat('por-validar', '1'), findsOneWidget);
      expect(dataOf(tester).match(pending.id)!.status, MatchStatus.finished);
    });

    testWidgets('"Reiniciar demostración" deshace la validación',
        (tester) async {
      phone(tester, tall);
      await pumpPanel(tester);
      await tapInRow(tester, fromFile, AdminPage.validate);
      await tester.pumpAndSettle();
      expect(points(tester, 'primera', 'ja'), 33);

      // Más (vuelve al menú) → Reiniciar demostración → Reiniciar.
      await tapNav(tester, 'Más');
      final reset = find.byKey(const ValueKey('mas-reiniciar'));
      await tester.scrollUntilVisible(
        reset,
        200,
        scrollable: find
            .descendant(
              of: find.byType(MasPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(reset);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('mas-reiniciar-confirmacion')),
          matching: find.text('Reiniciar'),
        ),
      );
      await settleAsync(tester);

      expect(points(tester, 'primera', 'ja'), 30);
      expect(
        dataOf(tester).match(fromFile)!.status,
        MatchStatus.pendingValidation,
      );

      await tester.scrollUntilVisible(
        adminEntry,
        -200,
        scrollable: find
            .descendant(
              of: find.byType(MasPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(adminEntry);
      await tester.pumpAndSettle();
      expect(inRow(fromFile, find.text(AdminPage.validate)), findsOneWidget);
      expect(inStat('por-validar', '1'), findsOneWidget);
    });

    testWidgets('"Validando…" deshabilitado mientras valida', (tester) async {
      SampleLeagueRepository.overrideSendingTimeForTesting(
        const Duration(seconds: 2),
      );
      phone(tester, tall);
      await pumpPanel(tester);

      await tapInRow(tester, fromFile, AdminPage.validate);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(inRow(fromFile, find.text(AdminPage.validating)), findsOneWidget);
      expect(
        inRow(fromFile, find.byType(CircularProgressIndicator)),
        findsOneWidget,
      );
      final button = tester.widget<FilledButton>(
        inRow(fromFile, find.byKey(const ValueKey('admin-validar'))),
      );
      expect(button.onPressed, isNull);
      expect(inStat('por-validar', '1'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(inRow(fromFile, find.text(AdminPage.validating)), findsNothing);
      expect(inRow(fromFile, find.text(AdminPage.validated)), findsOneWidget);
      expect(inStat('por-validar', '0'), findsOneWidget);
    });

    testWidgets('si el repositorio rechaza, muestra su mensaje y se puede '
        'reintentar', (tester) async {
      phone(tester, tall);
      final repo = _FailingRepository(
        const ScoresheetRejected('La papeleta de este partido ya está '
            'validada.'),
      );
      await pumpPanel(tester, repo: repo);

      await tapInRow(tester, fromFile, AdminPage.validate);
      await tester.pumpAndSettle();
      final error = find.byKey(const ValueKey('admin-error-$fromFile'));
      expect(
        find.descendant(
          of: row(fromFile),
          matching: find.text('La papeleta de este partido ya está validada.'),
        ),
        findsOneWidget,
      );
      expect(error, findsOneWidget);
      expect(inRow(fromFile, find.text(AdminPage.validate)), findsOneWidget);
      expect(inStat('por-validar', '1'), findsOneWidget);

      await tapInRow(tester, fromFile, AdminPage.validate);
      await tester.pump();
      expect(repo.calls, 2);
      await tester.pumpAndSettle();
      expect(error, findsOneWidget);
    });

    testWidgets('un error sin mensaje propio: aviso genérico', (tester) async {
      phone(tester, tall);
      await pumpPanel(
        tester,
        repo: _FailingRepository(StateError('sin conexión')),
      );

      await tapInRow(tester, fromFile, AdminPage.validate);
      await tester.pumpAndSettle();
      expect(
        inRow(fromFile, find.text(AdminPage.validateError)),
        findsOneWidget,
      );
    });
  });

  group('tamaños y modo oscuro', () {
    for (final size in const [Size(320, 640), Size(1280, 800)]) {
      testWidgets('sin desbordes a ${size.width.toInt()} px', (tester) async {
        phone(tester, size);
        await pumpPanel(tester);
        expect(tester.takeException(), isNull);

        await tapInRow(tester, fromFile, AdminPage.validate);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        if (size.width > 640) {
          expect(
            tester.getSize(row(fromFile)).width,
            lessThanOrEqualTo(AdminPage.maxContentWidth),
          );
        }

        await tester.drag(page, const Offset(0, -3000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }

    for (final width in const [320.0, 390.0]) {
      testWidgets('letra 1,5 a ${width.toInt()} px sin desbordes',
          (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        SampleLeagueRepository.overrideSendingTimeForTesting(
          const Duration(seconds: 2),
        );
        phone(tester, Size(width, 3200));
        await pumpPanel(tester);
        expect(tester.takeException(), isNull);

        // "Validando…" y "Validada" también caben.
        await tapInRow(tester, fromFile, AdminPage.validate);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(inRow(fromFile, find.text(AdminPage.validating)),
            findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        expect(inRow(fromFile, find.text(AdminPage.validated)),
            findsOneWidget);
        expect(tester.takeException(), isNull);

        // Las tarjetas de Gestión quedan dentro de la sección.
        final section = tester.getRect(
          find.byKey(const ValueKey('admin-gestion')),
        );
        for (var i = 0; i < AdminPage.tiles.length; i++) {
          final tile = tester.getRect(find.byKey(ValueKey('admin-gestion-$i')));
          expect(tile.right, lessThanOrEqualTo(section.right), reason: '$i');
          expect(tile.left, greaterThanOrEqualTo(section.left), reason: '$i');
        }
      });
    }

    testWidgets('modo oscuro sin errores', (tester) async {
      phone(tester, tall);
      await pumpPanel(tester, extra: {'appearance': 'dark'});
      final context = tester.element(find.text(AdminPage.title));
      expect(Theme.of(context).brightness, Brightness.dark);
      expect(tester.takeException(), isNull);

      await tapInRow(tester, fromFile, AdminPage.validate);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // "Validada" usa la tarjeta negra oscura, con su borde.
      final tag = tester
              .widget<Container>(find.byKey(const ValueKey('admin-validada')))
              .decoration!
          as BoxDecoration;
      expect(tag.color, AppColors.dark.blackCard);
      expect((tag.border! as Border).top.color, AppColors.dark.blackCardBorder);
    });
  });
}

/// Repositorio de muestra cuya validación siempre falla con [failure].
class _FailingRepository extends SampleLeagueRepository {
  final Object failure;
  int calls = 0;

  _FailingRepository(this.failure) : super(DiskBundle());

  @override
  Future<void> validateScoresheet(String matchId) {
    calls++;
    return Future.error(failure);
  }
}
