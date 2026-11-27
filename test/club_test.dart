import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/core/session.dart';
import 'package:anfa_chiguayante/core/theme.dart';
import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/league_repository.dart';
import 'package:anfa_chiguayante/data/league_scope.dart';
import 'package:anfa_chiguayante/features/club/club_page.dart';
import 'package:anfa_chiguayante/features/equipos/equipos_page.dart';
import 'package:anfa_chiguayante/features/jugador/jugador_page.dart';
import 'package:anfa_chiguayante/features/tabla/tabla_page.dart';
import 'package:anfa_chiguayante/shared/app_bottom_nav.dart';
import 'package:anfa_chiguayante/shared/club_shield.dart';
import 'package:anfa_chiguayante/shared/coming_soon.dart';
import 'package:anfa_chiguayante/shared/empty_notice.dart';
import 'package:anfa_chiguayante/shared/external_link.dart';
import 'package:anfa_chiguayante/shared/pill_chips.dart';
import 'package:anfa_chiguayante/shared/skeleton.dart';
import 'package:anfa_chiguayante/shared/striped_header.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Etapa 3: detalle del equipo (mockup "Club").
void main() {
  Map<String, dynamic> sampleJson() =>
      jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
          as Map<String, dynamic>;

  // Los valores esperados se calculan con los mismos datos de muestra.
  final data = LeagueData.fromJson(sampleJson());

  /// Datos de muestra con un cambio solo para la prueba (el archivo no se
  /// toca).
  LeagueData edited(void Function(Map<String, dynamic> json) edit) {
    final json = sampleJson();
    edit(json);
    return LeagueData.fromJson(json);
  }

  Map<String, dynamic> clubJson(Map<String, dynamic> json, String id) =>
      (json['clubes'] as List).cast<Map<String, dynamic>>().firstWhere(
        (c) => c['id'] == id,
      );

  void visitor([String? clubId, Map<String, Object> extra = const {}]) =>
      SharedPreferences.setMockInitialValues({
        'session_kind': 'visitor',
        'session_club': ?clubId,
        ...extra,
      });

  void account(String profile) => SharedPreferences.setMockInitialValues({
    'session_kind': 'account',
    'session_rut': testAccount(profile)['rut'] as String,
  });

  // Pantalla alta: todo el plantel queda construido.
  const tall = Size(390, 2400);

  final page = find.byType(ClubPage);
  Finder inPage(Finder f) => find.descendant(of: page, matching: f);

  final nav = find.byType(AppBottomNav);
  Finder tab(String label) =>
      find.descendant(of: nav, matching: find.text(label));

  String selectedTab(WidgetTester tester) {
    final bar = tester.widget<AppBottomNav>(nav);
    return bar.items[bar.selectedIndex].label;
  }

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(tab(label));
    await tester.pumpAndSettle();
  }

  Finder teamCard(String clubId) => find.descendant(
    of: find.byType(EquiposPage),
    matching: find.byKey(ValueKey('equipo-$clubId')),
  );

  /// Desde la grilla de Equipos (la app completa).
  Future<void> openFromTeams(WidgetTester tester, String clubId) async {
    await openTab(tester, 'Equipos');
    await tester.ensureVisible(teamCard(clubId));
    await tester.pumpAndSettle();
    await tester.tap(teamCard(clubId));
    await tester.pumpAndSettle();
  }

  Finder back() => find.bySemanticsLabel('Volver a equipos');

  // La pantalla sola, con un repositorio cuya tabla controla la prueba.
  Future<void> pumpPage(
    WidgetTester tester,
    String clubId, {
    LeagueData? league,
    StandingsRequest? onStandings,
    String? sessionClub = 'bo',
  }) async {
    final d = league ?? data;
    SharedPreferences.setMockInitialValues({});
    final session = SessionController();
    // La sesión queda puesta al instante; el guardado termina después.
    unawaited(session.enterAsVisitor(sessionClub));
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: SessionScope(
          controller: session,
          child: LeagueScope(
            data: d,
            repository: _TestRepository(
              d,
              onStandings ?? (s) => SynchronousFuture(d.standings(s)),
            ),
            child: ClubPage(club: d.club(clubId)!),
          ),
        ),
      ),
    );
  }

  Finder social(SocialNetwork network) =>
      inPage(find.byKey(ValueKey('red-${network.name}')));

  /// Cifra de una tarjeta ('club-posicion', 'club-puntos', 'club-lider').
  String cardValue(WidgetTester tester, String key) => tester
      .widget<Text>(
        find
            .descendant(
              of: inPage(find.byKey(ValueKey(key))),
              matching: find.byType(Text),
            )
            .first,
      )
      .data!;

  String selectedSerie(WidgetTester tester) =>
      tester.widget<PillChips>(inPage(find.byType(PillChips))).selected;

  List<String> chipNames(WidgetTester tester) =>
      tester.widget<PillChips>(inPage(find.byType(PillChips))).options;

  Future<void> pickSerie(WidgetTester tester, String serieId) async {
    final chip = find.descendant(
      of: inPage(find.byType(PillChips)),
      matching: find.text(data.serie(serieId)!.name),
    );
    // Los chips se desplazan a lo ancho: se trae el elegido a la vista.
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
  }

  /// Las tres tarjetas cuadran con `LeagueData.clubSummary`.
  void expectCards(WidgetTester tester, String clubId, String serieId) {
    final s = data.clubSummary(clubId, serieId)!;
    final reason = '$clubId en $serieId';
    expect(s.hasPlayed, isTrue, reason: reason);
    expect(
      cardValue(tester, 'club-posicion'),
      '${s.position}°',
      reason: reason,
    );
    expect(cardValue(tester, 'club-puntos'), '${s.points}', reason: reason);
    expect(
      cardValue(tester, 'club-lider'),
      s.isLeader ? '0' : '−${s.pointsBehindLeader}',
      reason: reason,
    );
  }

  Finder playerRow(String playerId) =>
      inPage(find.byKey(ValueKey('jugador-$playerId')));

  final playerRows = inPage(
    find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('jugador-'),
    ),
  );

  /// El plantel en pantalla es el de `LeagueData.roster`, en orden, con
  /// "Suspendido" solo en la fila de cada suspendido.
  void expectRoster(WidgetTester tester, String clubId, String serieId) {
    final roster = data.roster(clubId, serieId);
    expect(
      inPage(find.text('Plantel · ${data.serie(serieId)!.name}')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<Text>(
            inPage(find.byKey(const ValueKey('club-plantel-total'))),
          )
          .data,
      ClubPage.playersCount(roster.length),
    );
    expect(playerRows, findsNWidgets(roster.length));
    double? lastTop;
    for (final e in roster) {
      final row = playerRow(e.player.id);
      expect(
        find.descendant(of: row, matching: find.text('${e.player.number}')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row, matching: find.text(e.player.name)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row, matching: find.text('Suspendido')),
        e.suspended ? findsOneWidget : findsNothing,
        reason: e.player.name,
      );
      final top = tester.getTopLeft(row).dy;
      if (lastTop != null) expect(top, greaterThan(lastTop));
      lastTop = top;
    }
    expect(
      inPage(find.text('Suspendido')),
      findsNWidgets(roster.where((e) => e.suspended).length),
    );
  }

  // Un plantel con algún suspendido en los datos de muestra.
  final (suspendedClub, suspendedSerie) = () {
    for (final club in data.clubs) {
      for (final serie in data.seriesOf(club.id)) {
        if (data.roster(club.id, serie.id).any((e) => e.suspended)) {
          return (club.id, serie.id);
        }
      }
    }
    throw StateError('Los datos de muestra no tienen suspendidos');
  }();

  testWidgets('como el mockup: cabecera, redes, chips, tarjetas y plantel', (
    tester,
  ) async {
    phone(tester, tall);
    await pumpPage(tester, 'bo');
    await tester.pumpAndSettle();

    expect(inPage(find.text("Bernardo O'Higgins")), findsOneWidget);
    expect(inPage(find.text(ClubPage.subtitle)), findsOneWidget);
    expect(back(), findsOneWidget);
    expect(social(SocialNetwork.facebook), findsOneWidget);
    expect(social(SocialNetwork.instagram), findsOneWidget);

    // Chips con las series del club, en orden; abre en Primera.
    expect(chipNames(tester), [for (final s in data.seriesOf('bo')) s.name]);
    expect(selectedSerie(tester), 'Primera');

    // "4° · 36 · −13" del mockup salen de la tabla calculada.
    expectCards(tester, 'bo', 'primera');
    expect(data.clubSummary('bo', 'primera')!.pointsBehindLeader, 13);
    expect(cardValue(tester, 'club-lider'), '−13');
    expect(inPage(find.text('Posición')), findsOneWidget);
    expect(inPage(find.text('Puntos')), findsOneWidget);
    expect(inPage(find.text('Del líder')), findsOneWidget);

    // Las tres tarjetas, en una fila, del mismo alto; la del líder en
    // amarillo suave.
    final cards = [
      for (final k in ['club-posicion', 'club-puntos', 'club-lider'])
        tester.getRect(inPage(find.byKey(ValueKey(k)))),
    ];
    expect(cards.map((r) => r.top).toSet(), hasLength(1));
    expect(cards.map((r) => r.height).toSet(), hasLength(1));
    expect(cards[0].left, lessThan(cards[1].left));
    expect(cards[1].left, lessThan(cards[2].left));
    expect(
      find.descendant(
        of: inPage(find.byKey(const ValueKey('club-lider'))),
        matching: find.byWidgetPredicate(
          (w) =>
              w is Container &&
              (w.decoration as BoxDecoration?)?.color ==
                  AppColors.light.brandSoft,
        ),
      ),
      findsOneWidget,
    );

    expectRoster(tester, 'bo', 'primera');
    expect(inPage(find.text(ClubPage.rosterFootnote)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('redes sociales (opcionales por club)', () {
    // Las pruebas no salen de la app: se reemplaza la apertura del enlace.
    final launched = <Uri>[];
    var launchResult = true;
    var launchError = false;
    // Se corta en el único lanzador de la app (`ExternalLinks`).
    final original = ExternalLinks.launcher;
    setUp(() {
      launched.clear();
      launchResult = true;
      launchError = false;
      ExternalLinks.launcher = (url) async {
        launched.add(url);
        if (launchError) throw Exception('sin navegador');
        return launchResult;
      };
    });
    tearDown(() => ExternalLinks.launcher = original);

    testWidgets('con las dos: Facebook y luego Instagram', (tester) async {
      phone(tester);
      for (final id in ['bo', 'ua']) {
        await pumpPage(tester, id);
        await tester.pumpAndSettle();
        expect(social(SocialNetwork.facebook), findsOneWidget, reason: id);
        expect(social(SocialNetwork.instagram), findsOneWidget, reason: id);
        // En orden de lectura (si no caben en una línea, Instagram baja).
        final fb = tester.getTopLeft(social(SocialNetwork.facebook));
        final ig = tester.getTopLeft(social(SocialNetwork.instagram));
        expect(fb.dy < ig.dy || (fb.dy == ig.dy && fb.dx < ig.dx), isTrue);
      }
    });

    testWidgets('solo Instagram', (tester) async {
      phone(tester);
      for (final id in ['cs', 'ja']) {
        await pumpPage(tester, id);
        await tester.pumpAndSettle();
        expect(social(SocialNetwork.instagram), findsOneWidget, reason: id);
        expect(social(SocialNetwork.facebook), findsNothing, reason: id);
        expect(inPage(find.text('Facebook')), findsNothing, reason: id);
      }
    });

    testWidgets('solo Facebook', (tester) async {
      phone(tester);
      await pumpPage(tester, 'mg');
      await tester.pumpAndSettle();
      expect(social(SocialNetwork.facebook), findsOneWidget);
      expect(social(SocialNetwork.instagram), findsNothing);
      expect(inPage(find.text('Instagram')), findsNothing);
    });

    testWidgets('sin redes: ningún botón, y la cabecera sigue igual', (
      tester,
    ) async {
      phone(tester);
      final without = data.clubs.where((c) => !c.hasSocial).toList();
      expect(without.length, 12);
      for (final club in without.take(3)) {
        await pumpPage(tester, club.id);
        await tester.pumpAndSettle();
        expect(social(SocialNetwork.facebook), findsNothing, reason: club.id);
        expect(social(SocialNetwork.instagram), findsNothing, reason: club.id);
        expect(inPage(find.text(club.fullName)), findsOneWidget);
        expect(inPage(find.text(ClubPage.subtitle)), findsOneWidget);
      }
    });

    testWidgets('al tocar abre el enlace de esa red del club, sin aviso', (
      tester,
    ) async {
      phone(tester);
      await pumpPage(tester, 'bo');
      await tester.pumpAndSettle();
      final club = data.club('bo')!;

      for (final link in club.socialLinks) {
        await tester.tap(social(link.network));
        await tester.pumpAndSettle();
        expect(launched.last, Uri.parse(link.url));
        expect(find.text(ClubPage.socialNotice), findsNothing);
      }
      expect(launched, [for (final l in club.socialLinks) Uri.parse(l.url)]);
      expect(page, findsOneWidget);
      expect(find.byType(ComingSoon), findsNothing);
    });

    testWidgets('si el enlace no se puede abrir, avisa', (tester) async {
      phone(tester);
      await pumpPage(tester, 'mg');
      await tester.pumpAndSettle();

      launchResult = false;
      await tester.tap(social(SocialNetwork.facebook));
      await tester.pump();
      expect(find.text(ClubPage.socialNotice), findsOneWidget);
      await tester.pumpAndSettle();

      launchError = true;
      ScaffoldMessenger.of(tester.element(page)).removeCurrentSnackBar();
      await tester.pumpAndSettle();
      await tester.tap(social(SocialNetwork.facebook));
      await tester.pump();
      expect(find.text(ClubPage.socialNotice), findsOneWidget);
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('si se sale antes de que termine, no avisa ni falla', (
      tester,
    ) async {
      final pending = Completer<bool>();
      ExternalLinks.launcher = (url) {
        launched.add(url);
        return pending.future;
      };
      visitor('bo');
      phone(tester);
      await pumpApp(tester);
      await openFromTeams(tester, 'mg');
      await tester.tap(social(SocialNetwork.facebook));
      await tester.pump();
      expect(launched, hasLength(1));

      // Atrás del teléfono antes de que el lanzador responda.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      pending.complete(false);
      await tester.pumpAndSettle();
      expect(find.text(ClubPage.socialNotice), findsNothing);
      expect(tester.takeException(), isNull);
    });

    group('área táctil', () {
      Finder pillOf(SocialNetwork n) => find.descendant(
        of: social(n),
        matching: find.byKey(const ValueKey('red-pildora')),
      );

      /// Comprueba la composición del mockup: píldoras de 36 a 10 de la
      /// línea "Club · ANFA Caupolicán", 8 entre filas, 22 hasta el borde de
      /// la cabecera y el escudo centrado con lo que se ve.
      void expectComposition(WidgetTester tester, List<SocialNetwork> shown) {
        final subtitle = tester.getRect(inPage(find.text(ClubPage.subtitle)));
        final name = tester.getRect(
          inPage(find.text(tester.widget<ClubPage>(page).club.fullName)),
        );
        final pills = [for (final n in shown) tester.getRect(pillOf(n))];
        for (final p in pills) {
          expect(p.height, AppSizes.socialButton);
        }
        expect(pills.first.top - subtitle.bottom, AppSpacing.gap);
        final rows = pills.map((p) => p.top).toSet().toList()..sort();
        for (var i = 1; i < rows.length; i++) {
          expect(rows[i] - rows[i - 1], AppSizes.socialButton + AppSpacing.sm);
        }
        final lastBottom = pills
            .map((p) => p.bottom)
            .reduce((a, b) => a > b ? a : b);
        final header = tester.getRect(inPage(find.byType(StripedHeader)));
        expect(header.bottom - lastBottom, AppSpacing.clubHeaderBottom);
        final shield = tester.getRect(inPage(find.byType(ClubShield)));
        expect(
          (shield.center.dy - (name.top + lastBottom) / 2).abs(),
          lessThan(0.01),
        );
      }

      testWidgets('se dibuja de 36 y se toca en 44 sin mover la cabecera', (
        tester,
      ) async {
        phone(tester);
        await pumpPage(tester, 'mg');
        await tester.pumpAndSettle();

        final button = tester.getRect(social(SocialNetwork.facebook));
        final pill = tester.getRect(pillOf(SocialNetwork.facebook));
        expect(button.height, greaterThanOrEqualTo(AppSizes.touchTarget));
        expect(button.width, greaterThanOrEqualTo(AppSizes.touchTarget));
        expect(pill.height, AppSizes.socialButton);
        expect(pill.center.dy, closeTo(button.center.dy, 0.01));
        expectComposition(tester, [SocialNetwork.facebook]);

        // Un toque justo arriba y justo abajo de la píldora también abre.
        for (final dy in [-3.0, 3.0]) {
          final before = launched.length;
          await tester.tapAt(
            Offset(pill.center.dx, dy < 0 ? pill.top + dy : pill.bottom + dy),
          );
          await tester.pumpAndSettle();
          expect(launched.length, before + 1);
        }
      });

      testWidgets('con dos botones (en una o dos filas) la composición es '
          'la del mockup', (tester) async {
        phone(tester);
        await pumpPage(tester, 'bo');
        await tester.pumpAndSettle();
        expectComposition(tester, SocialNetwork.values);
      });

      testWidgets('sin redes la cabecera conserva su relleno', (tester) async {
        phone(tester);
        await pumpPage(tester, 'ap');
        await tester.pumpAndSettle();
        final header = tester.getRect(inPage(find.byType(StripedHeader)));
        final row = tester.getRect(
          find
              .ancestor(
                of: inPage(find.byType(ClubShield)),
                matching: find.byType(Row),
              )
              .first,
        );
        expect(header.bottom - row.bottom, AppSpacing.clubHeaderBottom);
      });
    });

    testWidgets('en la app, también abre el enlace', (tester) async {
      visitor('bo');
      phone(tester, tall);
      await pumpApp(tester);
      await openFromTeams(tester, 'ua');

      await tester.tap(social(SocialNetwork.instagram));
      await tester.pumpAndSettle();
      final instagram = data.club('ua')!.socialLinks.firstWhere(
        (l) => l.network == SocialNetwork.instagram,
      );
      expect(launched, [Uri.parse(instagram.url)]);
      expect(find.text(ClubPage.socialNotice), findsNothing);
      expect(page, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('series y tarjetas', () {
    testWidgets('cada serie del club cuadra con clubSummary y su plantel', (
      tester,
    ) async {
      phone(tester, tall);
      await pumpPage(tester, 'bo');
      await tester.pumpAndSettle();

      for (final serie in data.seriesOf('bo')) {
        await pickSerie(tester, serie.id);
        expect(selectedSerie(tester), serie.name);
        expectCards(tester, 'bo', serie.id);
        expectRoster(tester, 'bo', serie.id);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('el líder muestra 1° y 0 del líder', (tester) async {
      phone(tester, tall);
      final leader = data.standings('primera').first.club;
      final summary = data.clubSummary(leader.id, 'primera')!;
      expect(summary.isLeader, isTrue);
      expect(summary.pointsBehindLeader, 0);

      await pumpPage(tester, leader.id);
      await tester.pumpAndSettle();
      expect(selectedSerie(tester), 'Primera');
      expect(cardValue(tester, 'club-posicion'), '1°');
      expect(cardValue(tester, 'club-puntos'), '${summary.points}');
      expect(cardValue(tester, 'club-lider'), '0');
      expectCards(tester, leader.id, 'primera');
    });

    testWidgets('club sin Honor: sin ese chip y abre en Primera', (
      tester,
    ) async {
      phone(tester, tall);
      final withoutHonor = data.clubs
          .where((c) => !c.seriesIds.contains('honor'))
          .toList();
      expect(withoutHonor, hasLength(7));
      final club = withoutHonor.first;
      expect(data.clubSummary(club.id, 'honor'), isNull);

      await pumpPage(tester, club.id);
      await tester.pumpAndSettle();
      expect(chipNames(tester), isNot(contains('Honor')));
      expect(chipNames(tester), [
        for (final s in data.seriesOf(club.id)) s.name,
      ]);
      expect(selectedSerie(tester), 'Primera');
      expectCards(tester, club.id, 'primera');
    });

    testWidgets('club sin Primera: abre en la primera de sus series', (
      tester,
    ) async {
      phone(tester, tall);
      final league = edited((json) {
        (clubJson(json, 'bo')['series'] as List).remove('primera');
      });
      await pumpPage(tester, 'bo', league: league);
      await tester.pumpAndSettle();
      expect(chipNames(tester), isNot(contains('Primera')));
      expect(selectedSerie(tester), league.seriesOf('bo').first.name);
    });

    testWidgets('club sin resultados en la serie: "–" en posición y del '
        'líder', (tester) async {
      phone(tester, tall);
      final league = edited((json) {
        for (final m in (json['partidos'] as List).cast<Map>()) {
          if (m['serie'] == 'primera') m['estado'] = 'programado';
        }
      });
      final summary = league.clubSummary('bo', 'primera')!;
      expect(summary.hasPlayed, isFalse);

      await pumpPage(tester, 'bo', league: league);
      await tester.pumpAndSettle();
      expect(cardValue(tester, 'club-posicion'), '–');
      expect(cardValue(tester, 'club-puntos'), '0');
      expect(cardValue(tester, 'club-lider'), '–');
      expect(tester.takeException(), isNull);
    });

    testWidgets('plantel vacío: aviso, "0 jugadores" y el pie del mockup', (
      tester,
    ) async {
      phone(tester, tall);
      final league = edited((json) {
        (json['jugadores'] as List).removeWhere(
          (p) => (p as Map)['club'] == 'bo' && p['serie'] == 'primera',
        );
      });
      await pumpPage(tester, 'bo', league: league);
      await tester.pumpAndSettle();

      final empty = inPage(find.byKey(const ValueKey('club-plantel-vacio')));
      expect(empty, findsOneWidget);
      expect(
        find.descendant(of: empty, matching: find.text(ClubPage.emptyRoster)),
        findsOneWidget,
      );
      expect(inPage(find.text('0 jugadores')), findsOneWidget);
      expect(playerRows, findsNothing);
      expect(inPage(find.text(ClubPage.rosterFootnote)), findsOneWidget);
      // Las tarjetas siguen.
      expectCards(tester, 'bo', 'primera');
    });

    testWidgets('club sin series: aviso, sin chips, tarjetas ni plantel', (
      tester,
    ) async {
      phone(tester);
      final league = edited((json) => clubJson(json, 'bo')['series'] = []);
      await pumpPage(tester, 'bo', league: league);
      await tester.pumpAndSettle();

      expect(inPage(find.text("Bernardo O'Higgins")), findsOneWidget);
      expect(inPage(find.text(ClubPage.noSeries)), findsOneWidget);
      expect(inPage(find.byType(PillChips)), findsNothing);
      expect(inPage(find.byKey(const ValueKey('club-posicion'))), findsNothing);
      expect(playerRows, findsNothing);
    });

    test('textos de las tarjetas y del total', () {
      expect(ClubPage.behindLeaderText(null), '–');
      expect(ClubPage.positionText(null), '–');
      expect(ClubPage.playersCount(1), '1 jugador');
      expect(ClubPage.playersCount(11), '11 jugadores');
    });
  });

  group('plantel', () {
    testWidgets('la insignia "Suspendido" va dentro de la fila del '
        'suspendido', (tester) async {
      phone(tester, tall);
      await pumpPage(tester, suspendedClub);
      await tester.pumpAndSettle();
      await pickSerie(tester, suspendedSerie);

      final roster = data.roster(suspendedClub, suspendedSerie);
      final suspended = roster.firstWhere((e) => e.suspended);
      expect(data.isSuspended(suspended.player.id), isTrue);
      final row = playerRow(suspended.player.id);
      final badge = find.descendant(of: row, matching: find.text('Suspendido'));
      expect(badge, findsOneWidget);
      // Entre el nombre y la flecha, a la misma altura.
      final name = find.descendant(
        of: row,
        matching: find.text(suspended.player.name),
      );
      expect(
        tester.getCenter(badge).dx,
        greaterThan(tester.getCenter(name).dx),
      );
      expect(
        (tester.getCenter(badge).dy - tester.getCenter(row).dy).abs(),
        lessThan(2),
      );
      expectRoster(tester, suspendedClub, suspendedSerie);
    });

    testWidgets('tocar un jugador abre su perfil y vuelve', (tester) async {
      visitor('bo');
      phone(tester, tall);
      await pumpApp(tester);
      await openFromTeams(tester, 'bo');

      final first = data.roster('bo', 'primera').first.player;
      await tester.tap(playerRow(first.id));
      await tester.pumpAndSettle();
      final profile = find.byType(JugadorPage);
      expect(profile, findsOneWidget);
      expect(tester.widget<JugadorPage>(profile).playerId, first.id);
      // Dentro de Equipos, con la barra a la vista.
      expect(selectedTab(tester), 'Equipos');
      expect(nav.hitTestable(), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Volver'));
      await tester.pumpAndSettle();
      expect(profile, findsNothing);
      expect(page, findsOneWidget);
    });
  });

  group('navegación', () {
    testWidgets('desde Equipos: dentro de la pestaña, "Volver a equipos" y '
        'el atrás del teléfono vuelven a la grilla', (tester) async {
      visitor('bo');
      phone(tester, tall);
      await pumpApp(tester);
      await openFromTeams(tester, 'mg');

      expect(tester.widget<ClubPage>(page).club.id, 'mg');
      expect(selectedTab(tester), 'Equipos');
      expect(nav.hitTestable(), findsOneWidget);
      expect(
        tester.getRect(page).bottom,
        lessThanOrEqualTo(tester.getRect(nav).top),
      );

      await tester.tap(back());
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      expect(find.byType(EquiposPage), findsOneWidget);

      await tester.tap(teamCard('mg'));
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      expect(selectedTab(tester), 'Equipos');
      expect(find.byType(EquiposPage), findsOneWidget);
    });

    testWidgets('desde la Tabla: se abre en Equipos y "Volver a equipos" '
        'lleva a la grilla', (tester) async {
      visitor('bo');
      phone(tester, tall);
      await pumpApp(tester);
      await openTab(tester, 'Tabla');

      final club = data.standings('primera')[3].club;
      await tester.tap(
        find.descendant(
          of: find.byType(TablaPage),
          matching: find.byKey(ValueKey('tabla-${club.id}')),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<ClubPage>(page).club.id, club.id);
      expect(selectedTab(tester), 'Equipos');
      expectCards(tester, club.id, 'primera');

      await tester.tap(back());
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      expect(selectedTab(tester), 'Equipos');
      expect(find.byType(EquiposPage), findsOneWidget);
    });

    testWidgets('desde la Tabla, el atrás del teléfono vuelve a la grilla', (
      tester,
    ) async {
      visitor('bo');
      phone(tester, tall);
      await pumpApp(tester);
      await openTab(tester, 'Tabla');

      await tester.tap(
        find.descendant(
          of: find.byType(TablaPage),
          matching: find.byKey(const ValueKey('tabla-bo')),
        ),
      );
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      expect(selectedTab(tester), 'Equipos');
      expect(find.byType(EquiposPage), findsOneWidget);
    });
  });

  group('perfiles', () {
    /// Serie del jugador de una cuenta de prueba.
    String playerSerie(String profile) => data
        .serie(data.player(testAccount(profile)['jugador'] as String)!.serieId)!
        .name;

    final cases = <String, (void Function(), List<(String, String)>)>{
      'visitante sin club': (() => visitor(), [('bo', 'Primera')]),
      'visitante con club': (() => visitor('bo'), [('bo', 'Primera')]),
      'suscriptor': (
        () => account('suscriptor'),
        [
          (
            testAccount('suscriptor')['club'] as String,
            playerSerie('suscriptor'),
          ),
          ('ap', 'Primera'),
        ],
      ),
      'jugador sin suscripción': (
        () => account('jugador'),
        [
          (testAccount('jugador')['club'] as String, playerSerie('jugador')),
          ('bo', 'Primera'),
        ],
      ),
      'turno': (() => account('turno'), [('ap', 'Primera')]),
      'administrador': (() => account('admin'), [('ap', 'Primera')]),
    };

    for (final entry in cases.entries) {
      testWidgets('${entry.key}: serie inicial y el mismo detalle', (
        tester,
      ) async {
        final (setUp, expected) = entry.value;
        setUp();
        phone(tester, tall);
        await pumpApp(tester);

        for (final (clubId, serieName) in expected) {
          await openFromTeams(tester, clubId);
          final club = data.club(clubId)!;
          expect(inPage(find.text(club.fullName)), findsOneWidget);
          expect(selectedSerie(tester), serieName, reason: clubId);
          final serieId = data.series.firstWhere((s) => s.name == serieName).id;
          expectCards(tester, clubId, serieId);
          expect(
            playerRows,
            findsNWidgets(data.roster(clubId, serieId).length),
          );
          await tester.tap(back());
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
      });
    }

    test('la serie del jugador solo cuenta en su propio club', () {
      final account = data.users.firstWhere(
        (u) => u.profile == Profile.subscriber,
      );
      final session = Session(account: account, clubId: account.clubId);
      final own = data.player(account.playerId)!;
      expect(
        ClubPage.initialSerie(data.club(own.clubId)!, data, session)!.id,
        own.serieId,
      );
      final other = data.clubs.firstWhere((c) => c.id != own.clubId);
      expect(ClubPage.initialSerie(other, data, session)!.id, 'primera');
      expect(ClubPage.initialSerie(other, data, null)!.id, 'primera');
    });
  });

  group('carga y error', () {
    // Repositorio lento: cada pedido queda pendiente hasta que la prueba lo
    // responde.
    final pending = <(String, Completer<List<StandingRow>>)>[];
    Future<List<StandingRow>> slow(String serieId) {
      final c = Completer<List<StandingRow>>();
      pending.add((serieId, c));
      return c.future;
    }

    void answer(int index) {
      final (serieId, c) = pending[index];
      c.complete(data.standings(serieId));
    }

    setUp(pending.clear);

    final skeleton = inPage(find.byType(Skeleton));
    final positionCard = inPage(find.byKey(const ValueKey('club-posicion')));

    testWidgets('el esqueleto mide lo mismo que las tarjetas (con el borde)', (
      tester,
    ) async {
      phone(tester, tall);
      await pumpPage(tester, 'bo', onStandings: slow);
      await tester.pump();
      final loading = tester.getRect(skeleton);
      final rosterTop = tester.getTopLeft(
        inPage(find.byKey(const ValueKey('club-plantel'))),
      );

      answer(0);
      await tester.pumpAndSettle();
      final card = tester.getRect(positionCard);
      expect(card.height, loading.height);
      expect(card.top, loading.top);
      // El plantel no salta al llegar la tabla.
      expect(
        tester.getTopLeft(inPage(find.byKey(const ValueKey('club-plantel')))),
        rosterTop,
      );
    });

    testWidgets('esqueleto en las tarjetas mientras llega la tabla', (
      tester,
    ) async {
      phone(tester, tall);
      await pumpPage(tester, 'bo', onStandings: slow);
      await tester.pump();

      expect(skeleton, findsOneWidget);
      expect(positionCard, findsNothing);
      // Lo que ya se conoce se ve: cabecera, chips y plantel.
      expect(inPage(find.text("Bernardo O'Higgins")), findsOneWidget);
      expect(selectedSerie(tester), 'Primera');
      expect(playerRows, findsNWidgets(data.roster('bo', 'primera').length));
      expect(pending.single.$1, 'primera');

      answer(0);
      await tester.pumpAndSettle();
      expect(skeleton, findsNothing);
      expectCards(tester, 'bo', 'primera');
    });

    testWidgets('el esqueleto vuelve al cambiar de serie y descarta la '
        'respuesta vieja', (tester) async {
      phone(tester, tall);
      await pumpPage(tester, 'bo', onStandings: slow);
      await tester.pump();

      final honor = find.descendant(
        of: inPage(find.byType(PillChips)),
        matching: find.text('Honor'),
      );
      await tester.tap(honor);
      await tester.pump();
      expect(pending.map((p) => p.$1), ['primera', 'honor']);
      expect(skeleton, findsOneWidget);

      // La vieja llega antes que la nueva: se ignora.
      answer(0);
      await tester.pump();
      expect(skeleton, findsOneWidget);
      expect(positionCard, findsNothing);

      answer(1);
      await tester.pumpAndSettle();
      expectCards(tester, 'bo', 'honor');
    });

    testWidgets('si falla, avisa y permite reintentar', (tester) async {
      phone(tester, tall);
      var calls = 0;
      await pumpPage(
        tester,
        'bo',
        onStandings: (s) {
          calls++;
          return calls == 1
              ? Future<List<StandingRow>>.error(Exception('sin conexión'))
              : SynchronousFuture(data.standings(s));
        },
      );
      await tester.pumpAndSettle();

      expect(inPage(find.text(ClubPage.loadError)), findsOneWidget);
      expect(positionCard, findsNothing);
      // El plantel no depende de la tabla.
      expect(playerRows, findsWidgets);

      await tester.tap(inPage(find.text('Reintentar')));
      await tester.pumpAndSettle();
      expect(inPage(find.text(ClubPage.loadError)), findsNothing);
      expectCards(tester, 'bo', 'primera');
    });

    testWidgets('un error al pedir la tabla también se avisa', (tester) async {
      phone(tester);
      await pumpPage(
        tester,
        'bo',
        onStandings: (s) => throw StateError('sin repositorio'),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(inPage(find.text(ClubPage.loadError)), findsOneWidget);
    });
  });

  testWidgets('modo oscuro: colores del tema y sin errores', (tester) async {
    visitor('bo', {'appearance': 'dark'});
    phone(tester, tall);
    await pumpApp(tester);
    await openFromTeams(tester, suspendedClub);
    await pickSerie(tester, suspendedSerie);

    expect(Theme.of(tester.element(page)).brightness, Brightness.dark);
    expect(tester.takeException(), isNull);

    Finder colored(Finder scope, Color color) => find.descendant(
      of: scope,
      matching: find.byWidgetPredicate(
        (w) =>
            w is Container && (w.decoration as BoxDecoration?)?.color == color,
      ),
    );
    expect(
      colored(
        inPage(find.byKey(const ValueKey('club-lider'))),
        AppColors.dark.brandSoft,
      ),
      findsOneWidget,
    );
    expect(
      colored(
        inPage(find.byKey(const ValueKey('club-puntos'))),
        AppColors.dark.surface,
      ),
      findsOneWidget,
    );
    // La insignia negra con borde, para distinguirse en oscuro.
    final suspended = data
        .roster(suspendedClub, suspendedSerie)
        .firstWhere((e) => e.suspended);
    final badge = find.ancestor(
      of: find.descendant(
        of: playerRow(suspended.player.id),
        matching: find.text('Suspendido'),
      ),
      matching: find.byWidgetPredicate(
        (w) =>
            w is Container &&
            (w.decoration as BoxDecoration?)?.color == AppColors.dark.blackCard,
      ),
    );
    expect(badge, findsOneWidget);
    expectCards(tester, suspendedClub, suspendedSerie);
  });

  group('tamaños', () {
    for (final size in const [Size(320, 640), Size(1280, 800)]) {
      testWidgets('sin desbordes a ${size.width.toInt()} px', (tester) async {
        visitor('bo');
        phone(tester, size);
        await pumpApp(tester);
        await openFromTeams(tester, 'bo');
        expect(page, findsOneWidget);
        expect(tester.takeException(), isNull);

        for (final serie in ['honor', 'senior', 'infantil-2']) {
          await pickSerie(tester, serie);
          expect(tester.takeException(), isNull);
        }
        final scroll = inPage(
          find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          ),
        );
        await tester.drag(scroll, const Offset(0, -3000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(inPage(find.text(ClubPage.rosterFootnote)), findsOneWidget);

        if (size.width > ClubPage.maxContentWidth) {
          expect(
            tester
                .getSize(inPage(find.byKey(const ValueKey('club-plantel'))))
                .width,
            lessThanOrEqualTo(ClubPage.maxContentWidth),
          );
        }
      });
    }

    testWidgets('a 320 px un nombre con una palabra que no cabe se achica', (
      tester,
    ) async {
      phone(tester, const Size(320, 800));
      await pumpPage(tester, 'fb');
      await tester.pumpAndSettle();
      final name = tester.renderObject<RenderParagraph>(
        inPage(find.text('Ferrobadminton')),
      );
      final fontSize = (name.text as TextSpan).style!.fontSize!;
      expect(fontSize, lessThan(AppText.clubNameSize));
      expect(fontSize, greaterThanOrEqualTo(AppText.clubNameSize * 0.7));
      expect(tester.takeException(), isNull);
    });

    for (final width in const [320.0, 390.0]) {
      testWidgets('con letra grande (1,5) a ${width.toInt()} px no se '
          'desborda', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        phone(tester, Size(width, 3200));

        for (final id in ['bo', 'fb', suspendedClub]) {
          await pumpPage(tester, id);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: id);
        }
        await pickSerie(tester, suspendedSerie);
        expect(tester.takeException(), isNull);
        expectRoster(tester, suspendedClub, suspendedSerie);

        // Las tres tarjetas siguen del mismo alto.
        final heights = {
          for (final k in ['club-posicion', 'club-puntos', 'club-lider'])
            tester.getSize(inPage(find.byKey(ValueKey(k)))).height,
        };
        expect(heights, hasLength(1));
      });
    }
  });

  testWidgets('el aviso vacío del plantel usa el diseño del mockup', (
    tester,
  ) async {
    phone(tester);
    final league = edited((json) {
      (json['jugadores'] as List).removeWhere(
        (p) => (p as Map)['club'] == 'mg' && p['serie'] == 'primera',
      );
    });
    await pumpPage(tester, 'mg', league: league);
    await tester.pumpAndSettle();
    expect(inPage(find.byType(EmptyNotice)), findsOneWidget);
  });
}

typedef StandingsRequest = Future<List<StandingRow>> Function(String serieId);

/// Repositorio de prueba: los datos de muestra y una tabla a pedido.
class _TestRepository with NoScoresheets implements LeagueRepository {
  final LeagueData data;
  final StandingsRequest onStandings;

  _TestRepository(this.data, this.onStandings);

  @override
  Future<LeagueData> load() => SynchronousFuture(data);

  @override
  Future<List<Match>> fixture(int round, String serieId) =>
      SynchronousFuture(data.fixture(round, serieId));

  @override
  Future<List<StandingRow>> standings(String serieId) => onStandings(serieId);

  @override
  Future<List<NewsItem>> news([NewsType? type]) =>
      SynchronousFuture(data.newsOf(type));
}
