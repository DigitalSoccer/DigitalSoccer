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
import 'package:anfa_chiguayante/features/tabla/tabla_page.dart';
import 'package:anfa_chiguayante/shared/app_bottom_nav.dart';
import 'package:anfa_chiguayante/shared/fitted_name.dart';
import 'package:anfa_chiguayante/shared/pill_chips.dart';
import 'package:anfa_chiguayante/shared/skeleton.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Etapa 3: pantalla Clasificación (Tabla).
void main() {
  // Los valores esperados se calculan con los mismos datos de muestra.
  final data = LeagueData.fromJson(
    jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
        as Map<String, dynamic>,
  );

  void visitor([String? clubId]) => SharedPreferences.setMockInitialValues({
    'session_kind': 'visitor',
    'session_club': ?clubId,
  });

  void account(String profile, {Map<String, Object> extra = const {}}) =>
      SharedPreferences.setMockInitialValues({
        'session_kind': 'account',
        'session_rut': testAccount(profile)['rut'] as String,
        ...extra,
      });

  // Pantalla alta: todas las filas de la tabla quedan construidas.
  const tall = Size(390, 2000);

  Future<void> openTabla(WidgetTester tester) async {
    await pumpApp(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(AppBottomNav),
        matching: find.text('Tabla'),
      ),
    );
    await tester.pumpAndSettle();
  }

  final page = find.byType(TablaPage);

  Finder rowOf(String clubId) => find.descendant(
    of: page,
    matching: find.byKey(ValueKey('tabla-$clubId')),
  );

  // Todas las filas de clubes de la tabla.
  final rows = find.descendant(
    of: page,
    matching: find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('tabla-'),
    ),
  );

  /// Textos de una fila en orden: posición, iniciales del escudo, nombre,
  /// V, E, D y puntos.
  List<String?> textsOf(WidgetTester tester, Finder row) => [
    for (final t in tester.widgetList<Text>(
      find.descendant(of: row, matching: find.byType(Text)),
    ))
      t.data,
  ];

  List<String?> expectedTexts(StandingRow r) => [
    '${r.position}',
    r.club.initials,
    r.club.name,
    '${r.won}',
    '${r.drawn}',
    '${r.lost}',
    '${r.points}',
  ];

  String selectedSerie(WidgetTester tester) => tester
      .widget<PillChips>(
        find.descendant(of: page, matching: find.byType(PillChips)),
      )
      .selected;

  Future<void> pickSerie(WidgetTester tester, String serieId) async {
    final chip = find.descendant(
      of: find.descendant(of: page, matching: find.byType(PillChips)),
      matching: find.text(data.serie(serieId)!.name),
    );
    // Los chips se desplazan a lo ancho: se trae el elegido a la vista.
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
  }

  /// Filas resaltadas como club propio (fondo amarillo suave).
  Finder ownRowsIn(Finder scope, AppColors colors) => find.descendant(
    of: scope,
    matching: find.byWidgetPredicate(
      (w) => w is Material && w.color == colors.ownTeam,
    ),
  );

  /// Insignias amarillas de líder.
  Finder leaderBadgesIn(Finder scope) => find.descendant(
    of: scope,
    matching: find.byWidgetPredicate(
      (w) =>
          w is DecoratedBox &&
          w.decoration is BoxDecoration &&
          (w.decoration as BoxDecoration).color == AppColors.light.brand,
    ),
  );

  /// Comprueba que la tabla en pantalla es la que calcula `LeagueData`.
  void expectTableOf(WidgetTester tester, String serieId) {
    final table = data.standings(serieId);
    expect(rows, findsNWidgets(table.length), reason: serieId);
    double? lastTop;
    for (final r in table) {
      final row = rowOf(r.club.id);
      expect(textsOf(tester, row), expectedTexts(r), reason: r.club.name);
      // En el mismo orden que la tabla calculada.
      final top = tester.getTopLeft(row).dy;
      if (lastTop != null) expect(top, greaterThan(lastTop));
      lastTop = top;
    }
  }

  // La pantalla sola, con un repositorio cuya tabla controla la prueba.
  Future<void> pumpPage(
    WidgetTester tester,
    StandingsRequest onStandings, {
    String? clubId = 'bo',
  }) async {
    SharedPreferences.setMockInitialValues({});
    final session = SessionController();
    // La sesión queda puesta al instante; el guardado termina después.
    unawaited(session.enterAsVisitor(clubId));
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: SessionScope(
          controller: session,
          child: LeagueScope(
            data: data,
            repository: _TestRepository(data, onStandings),
            child: const Scaffold(body: TablaPage()),
          ),
        ),
      ),
    );
  }

  Future<List<StandingRow>> instant(String serieId) =>
      SynchronousFuture(data.standings(serieId));

  testWidgets('la tabla cuadra con lo que calcula LeagueData', (tester) async {
    visitor('bo');
    phone(tester, tall);
    await openTabla(tester);

    expect(
      find.descendant(of: page, matching: find.text('Clasificación')),
      findsOneWidget,
    );
    expect(find.text('Campeonato ANFA Caupolicán'), findsOneWidget);
    expect(selectedSerie(tester), 'Primera');

    // Encabezado del mockup.
    for (final label in ['#', 'CLUB', 'V', 'E', 'D', 'PTS']) {
      expect(
        find.descendant(of: page, matching: find.text(label)),
        findsOneWidget,
        reason: label,
      );
    }
    expectTableOf(tester, 'primera');
    expect(find.text(TablaPage.legend), findsOneWidget);

    // Las cifras salen de los resultados: V, E y D suman los partidos
    // jugados y los puntos son 3 por victoria y 1 por empate.
    for (final r in data.standings('primera')) {
      expect(r.won + r.drawn + r.lost, r.played);
      expect(r.points, r.won * 3 + r.drawn);
    }
  });

  testWidgets('el líder lleva su posición sobre amarillo', (tester) async {
    visitor('bo');
    phone(tester, tall);
    await openTabla(tester);

    final table = data.standings('primera');
    final leaders = table.where((r) => r.position == 1).toList();
    expect(leaders, isNotEmpty);
    expect(leaderBadgesIn(rows), findsNWidgets(leaders.length));
    for (final r in leaders) {
      expect(leaderBadgesIn(rowOf(r.club.id)), findsOneWidget);
    }
  });

  testWidgets('la insignia del líder mide lo del mockup (unos 21 px)', (
    tester,
  ) async {
    visitor('bo');
    phone(tester, tall);
    await openTabla(tester);

    final leader = data.standings('primera').first;
    final badge = leaderBadgesIn(rowOf(leader.club.id));
    // 14 de letra con interlineado normal de Montserrat (1,22) más 2 arriba
    // y 2 abajo (`padding: 2px 0`).
    final expected = 14 * AppText.normalLineHeight + 2 * AppSpacing.hairline;
    expect(
      tester.getSize(badge).height,
      moreOrLessEquals(expected, epsilon: 0.5),
    );
    expect(tester.getSize(badge).height, inInclusiveRange(21, 22));
  });

  testWidgets('el lector de pantalla anuncia la fila de tu equipo', (
    tester,
  ) async {
    visitor('bo');
    phone(tester, tall);
    await openTabla(tester);

    String labelOf(String clubId) => tester
        .widget<Semantics>(
          find
              .descendant(
                of: rowOf(clubId),
                matching: find.byWidgetPredicate(
                  (w) => w is Semantics && w.properties.button == true,
                ),
              )
              .first,
        )
        .properties
        .label!;

    final own = data.standingOf('primera', 'bo')!;
    expect(labelOf('bo'), startsWith('Posición ${own.position}. '));
    expect(labelOf('bo'), endsWith('Tu equipo'));
    for (final r in data.standings('primera')) {
      if (r.club.id == 'bo') continue;
      expect(
        labelOf(r.club.id),
        isNot(contains('Tu equipo')),
        reason: r.club.name,
      );
    }
  });

  testWidgets('cambiar de serie muestra su tabla', (tester) async {
    visitor('bo');
    phone(tester, tall);
    await openTabla(tester);

    for (final serie in data.series) {
      await pickSerie(tester, serie.id);
      expect(selectedSerie(tester), serie.name);
      expectTableOf(tester, serie.id);
    }
  });

  testWidgets('Honor: 10 equipos, sin los clubes que no tienen equipo', (
    tester,
  ) async {
    visitor('bo');
    phone(tester, tall);
    await openTabla(tester);
    await pickSerie(tester, 'honor');

    final honor = data.standings('honor');
    expect(honor.length, 10);
    expect(rows, findsNWidgets(10));
    for (final club in data.clubs) {
      expect(
        rowOf(club.id),
        club.seriesIds.contains('honor') ? findsOneWidget : findsNothing,
        reason: club.name,
      );
    }
  });

  testWidgets('con igual puntaje comparten posición y van por nombre', (
    tester,
  ) async {
    // Una serie de los datos con al menos un empate en puntos.
    final serie = data.series.firstWhere((s) {
      final t = data.standings(s.id);
      return {for (final r in t) r.points}.length < t.length;
    });
    visitor('bo');
    phone(tester, tall);
    await openTabla(tester);
    await pickSerie(tester, serie.id);

    final table = data.standings(serie.id);
    var ties = 0;
    for (var i = 1; i < table.length; i++) {
      final a = table[i - 1], b = table[i];
      if (a.points != b.points) continue;
      ties++;
      expect(textsOf(tester, rowOf(a.club.id)).first, '${a.position}');
      expect(textsOf(tester, rowOf(b.club.id)).first, '${a.position}');
      expect(a.club.name.compareTo(b.club.name), lessThan(0));
      expect(
        tester.getTopLeft(rowOf(a.club.id)).dy,
        lessThan(tester.getTopLeft(rowOf(b.club.id)).dy),
      );
    }
    expect(ties, greaterThan(0));
    // Tras un empate, la posición salta (1, 2, 2, 4…).
    for (final r in table) {
      expect(r.position, 1 + table.where((o) => o.points > r.points).length);
    }
  });

  group('empates con clubes sin partidos', () {
    // Copia de los datos sin los partidos de A. Prat en Senior: queda con 0
    // puntos y sin jugar, empatado con El Tigre (0 puntos, todos perdidos).
    final variant = LeagueData(
      season: data.season,
      validatedRounds: data.validatedRounds,
      currentRound: data.currentRound,
      series: data.series,
      clubs: data.clubs,
      rounds: data.rounds,
      matches: [
        for (final m in data.matches)
          if (!(m.serieId == 'senior' && m.involves('ap'))) m,
      ],
      players: data.players,
      news: data.news,
      documents: data.documents,
      users: data.users,
    );

    test('con igual puntaje, el que no ha jugado va después del que sí', () {
      final table = variant.standings('senior');
      final ap = table.indexWhere((r) => r.club.id == 'ap');
      final et = table.indexWhere((r) => r.club.id == 'et');
      expect(table[ap].played, 0);
      expect(table[et].played, greaterThan(0));
      expect(table[ap].points, table[et].points);
      // "A. Prat" va antes que "El Tigre" por nombre, pero no ha jugado.
      expect(
        data.club('ap')!.name.compareTo(data.club('et')!.name),
        lessThan(0),
      );
      expect(ap, greaterThan(et));
      // La posición sigue compartida.
      expect(table[ap].position, table[et].position);
      // Entre los que sí jugaron, el orden sigue por puntos y nombre.
      final played = [
        for (final r in table)
          if (r.played > 0) r,
      ];
      for (var i = 1; i < played.length; i++) {
        final a = played[i - 1], b = played[i];
        expect(
          a.points > b.points ||
              (a.points == b.points && a.club.name.compareTo(b.club.name) < 0),
          isTrue,
        );
      }
    });

    testWidgets('en pantalla: atenuado, con "–" y al final de su grupo', (
      tester,
    ) async {
      phone(tester, tall);
      await pumpPage(tester, (s) => SynchronousFuture(variant.standings(s)));
      await tester.pumpAndSettle();
      await pickSerie(tester, 'senior');

      final ap = rowOf('ap'), et = rowOf('et');
      expect(tester.getTopLeft(ap).dy, greaterThan(tester.getTopLeft(et).dy));
      expect(textsOf(tester, ap).first, '–');
      expect(
        find.descendant(of: ap, matching: find.byType(Opacity)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: et, matching: find.byType(Opacity)),
        findsNothing,
      );
    });
  });

  group('perfiles', () {
    testWidgets('visitante con club: su fila resaltada', (tester) async {
      visitor('bo');
      phone(tester, tall);
      await openTabla(tester);

      expect(selectedSerie(tester), 'Primera');
      expect(ownRowsIn(rowOf('bo'), AppColors.light), findsOneWidget);
      expect(ownRowsIn(rows, AppColors.light), findsOneWidget);
    });

    testWidgets('visitante sin club: Primera y sin resaltado', (tester) async {
      visitor();
      phone(tester, tall);
      await openTabla(tester);

      expect(selectedSerie(tester), 'Primera');
      expectTableOf(tester, 'primera');
      expect(ownRowsIn(rows, AppColors.light), findsNothing);
    });

    testWidgets('suscriptor: abre en su serie con su club resaltado', (
      tester,
    ) async {
      account('suscriptor');
      phone(tester, tall);
      await openTabla(tester);

      final player = data.player(
        testAccount('suscriptor')['jugador'] as String,
      )!;
      expect(selectedSerie(tester), data.serie(player.serieId)!.name);
      expectTableOf(tester, player.serieId);
      expect(ownRowsIn(rowOf(player.clubId), AppColors.light), findsOneWidget);
      expect(ownRowsIn(rows, AppColors.light), findsOneWidget);
    });

    testWidgets('jugador sin suscripción: su serie y su club', (tester) async {
      account('jugador');
      phone(tester, tall);
      await openTabla(tester);

      final player = data.player(testAccount('jugador')['jugador'] as String)!;
      expect(selectedSerie(tester), data.serie(player.serieId)!.name);
      expect(ownRowsIn(rowOf(player.clubId), AppColors.light), findsOneWidget);
      expect(ownRowsIn(rows, AppColors.light), findsOneWidget);
    });

    testWidgets('turno: Primera con su club resaltado', (tester) async {
      account('turno');
      phone(tester, tall);
      await openTabla(tester);

      final clubId = testAccount('turno')['club'] as String;
      expect(selectedSerie(tester), 'Primera');
      expect(ownRowsIn(rowOf(clubId), AppColors.light), findsOneWidget);
      expect(ownRowsIn(rows, AppColors.light), findsOneWidget);
    });

    testWidgets('administrador: Primera sin club propio', (tester) async {
      account('admin');
      phone(tester, tall);
      await openTabla(tester);

      expect(selectedSerie(tester), 'Primera');
      expectTableOf(tester, 'primera');
      expect(ownRowsIn(rows, AppColors.light), findsNothing);
    });

    testWidgets('el resaltado sigue al club en otra serie y falta si no '
        'tiene equipo', (tester) async {
      final withoutHonor = data.clubs.firstWhere(
        (c) => !c.seriesIds.contains('honor'),
      );
      visitor(withoutHonor.id);
      phone(tester, tall);
      await openTabla(tester);

      expect(
        ownRowsIn(rowOf(withoutHonor.id), AppColors.light),
        findsOneWidget,
      );
      await pickSerie(tester, 'honor');
      expect(rowOf(withoutHonor.id), findsNothing);
      expect(ownRowsIn(rows, AppColors.light), findsNothing);
    });
  });

  testWidgets('tocar un club abre su detalle en Equipos',
      (tester) async {
    visitor('bo');
    phone(tester);
    await openTabla(tester);

    await tester.tap(rowOf(data.standings('primera').first.club.id));
    await tester.pumpAndSettle();
    final detail = find.byType(ClubPage);
    expect(detail, findsOneWidget);
    expect(tester.widget<ClubPage>(detail).club.id,
        data.standings('primera').first.club.id);
    // Como el mockup "Club": dentro de Equipos, con la barra a la vista.
    final nav = tester.widget<AppBottomNav>(find.byType(AppBottomNav));
    expect(nav.items[nav.selectedIndex].label, 'Equipos');

    // "Atrás" vuelve a los clubes ("Volver a equipos" del mockup) y la
    // tabla sigue en su pestaña.
    await tester.tap(find.bySemanticsLabel('Volver a equipos'));
    await tester.pumpAndSettle();
    expect(find.byType(EquiposPage), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(AppBottomNav),
        matching: find.text('Tabla'),
      ),
    );
    await tester.pumpAndSettle();
    expect(page, findsOneWidget);
  });

  testWidgets('con el lector de pantalla, el doble toque abre el club', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    visitor('bo');
    phone(tester);
    await openTabla(tester);

    final leader = data.standings('primera').first;
    tester.semantics.tap(
      find.semantics.byPredicate(
        (n) =>
            n.label.startsWith('Posición ${leader.position}. '
                '${leader.club.name}. ') &&
            n.getSemanticsData().hasAction(SemanticsAction.tap),
      ),
    );
    await tester.pumpAndSettle();
    final detail = find.byType(ClubPage);
    expect(detail, findsOneWidget);
    expect(tester.widget<ClubPage>(detail).club.id, leader.club.id);
    handle.dispose();
  });

  testWidgets('"Ver tabla completa" de Inicio abre la tabla', (tester) async {
    visitor('bo');
    phone(tester);
    await pumpApp(tester);

    await tester.ensureVisible(find.text('Ver tabla completa'));
    await tester.tap(find.text('Ver tabla completa'));
    await tester.pumpAndSettle();
    expect(page, findsOneWidget);
    expect(selectedSerie(tester), 'Primera');
    expect(rowOf('bo'), findsOneWidget);
  });

  group('carga, error y vacío', () {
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

    final skeleton = find.byType(Skeleton);
    const emptyTitle = 'Aún no hay tabla para esta serie';

    testWidgets('muestra el esqueleto mientras llega la tabla', (tester) async {
      phone(tester, tall);
      await pumpPage(tester, slow);
      await tester.pump();

      expect(skeleton, findsOneWidget);
      expect(rows, findsNothing);
      // Lo que ya se conoce se ve: título y serie.
      expect(find.text('Clasificación'), findsOneWidget);
      expect(selectedSerie(tester), 'Primera');
      expect(pending.single.$1, 'primera');

      answer(0);
      await tester.pumpAndSettle();
      expect(skeleton, findsNothing);
      expectTableOf(tester, 'primera');
    });

    testWidgets('el esqueleto vuelve al cambiar de serie', (tester) async {
      phone(tester, tall);
      await pumpPage(tester, slow);
      answer(0);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Honor'));
      await tester.pump();
      expect(skeleton, findsOneWidget);
      expect(rows, findsNothing);
      answer(1);
      await tester.pumpAndSettle();
      expect(skeleton, findsNothing);
      expectTableOf(tester, 'honor');
    });

    testWidgets('descarta la respuesta vieja al cambiar de serie', (
      tester,
    ) async {
      phone(tester, tall);
      await pumpPage(tester, slow);
      await tester.pump();

      await tester.tap(find.text('Honor'));
      await tester.pump();
      expect(pending.map((p) => p.$1), ['primera', 'honor']);

      // La vieja llega antes que la nueva: se ignora.
      answer(0);
      await tester.pump();
      expect(skeleton, findsOneWidget);
      expect(rows, findsNothing);

      answer(1);
      await tester.pumpAndSettle();
      expectTableOf(tester, 'honor');
    });

    testWidgets('si falla, avisa y permite reintentar', (tester) async {
      phone(tester);
      var calls = 0;
      await pumpPage(tester, (s) {
        calls++;
        return calls == 1
            ? Future<List<StandingRow>>.error(Exception('sin conexión'))
            : SynchronousFuture(data.standings(s));
      });
      await tester.pumpAndSettle();

      expect(find.text('No pudimos cargar la tabla.'), findsOneWidget);
      expect(rows, findsNothing);

      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('No pudimos cargar la tabla.'), findsNothing);
      expect(rows, findsWidgets);
    });

    testWidgets('un error al pedir la tabla también se avisa', (tester) async {
      phone(tester);
      await pumpPage(tester, (s) => throw StateError('sin repositorio'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('No pudimos cargar la tabla.'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
    });

    testWidgets('serie sin clubes: aviso del mockup', (tester) async {
      phone(tester);
      await pumpPage(tester, (s) => SynchronousFuture(const []));
      await tester.pumpAndSettle();

      expect(find.text(emptyTitle), findsOneWidget);
      expect(
        find.text(
          'Se completa automáticamente cuando el turno carga los '
          'primeros resultados.',
        ),
        findsOneWidget,
      );
      expect(rows, findsNothing);
      expect(find.text(TablaPage.legend), findsNothing);
    });

    // Copia de una fila como si el club aún no tuviera resultados.
    StandingRow withoutResults(StandingRow r) => StandingRow(
      club: r.club,
      position: r.position,
      played: 0,
      won: 0,
      drawn: 0,
      lost: 0,
      goalsFor: 0,
      goalsAgainst: 0,
      points: 0,
    );

    testWidgets('serie sin resultados aún: aviso del mockup', (tester) async {
      phone(tester);
      await pumpPage(
        tester,
        (s) => SynchronousFuture([
          for (final r in data.standings(s)) withoutResults(r),
        ]),
      );
      await tester.pumpAndSettle();

      expect(find.text(emptyTitle), findsOneWidget);
      expect(rows, findsNothing);
    });

    testWidgets('un club sin resultados va atenuado y con "–"', (tester) async {
      phone(tester, tall);
      final table = data.standings('primera');
      final last = table.last;
      await pumpPage(
        tester,
        (s) => SynchronousFuture([
          ...table.take(table.length - 1),
          withoutResults(last),
        ]),
      );
      await tester.pumpAndSettle();

      final row = rowOf(last.club.id);
      expect(textsOf(tester, row), [
        '–',
        last.club.initials,
        last.club.name,
        '–',
        '–',
        '–',
        '0',
      ]);
      final opacity = find.descendant(of: row, matching: find.byType(Opacity));
      expect(tester.widget<Opacity>(opacity).opacity, AppOpacity.dimmed);
      // Los demás no van atenuados.
      expect(
        find.descendant(of: page, matching: find.byType(Opacity)),
        findsOneWidget,
      );
      expect(find.text(emptyTitle), findsNothing);
    });
  });

  group('tamaños', () {
    for (final size in const [Size(320, 640), Size(1280, 800)]) {
      testWidgets('sin desbordes a ${size.width.toInt()} px', (tester) async {
        visitor('bo');
        phone(tester, size);
        await openTabla(tester);
        expect(tester.takeException(), isNull);

        for (final serie in ['honor', 'senior']) {
          await pickSerie(tester, serie);
          expect(tester.takeException(), isNull);
        }
        final scroll = find.descendant(
          of: page,
          matching: find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          ),
        );
        await tester.drag(scroll, const Offset(0, -3000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        if (size.width > TablaPage.maxContentWidth) {
          expect(
            tester.getSize(rows.first).width,
            lessThanOrEqualTo(TablaPage.maxContentWidth),
          );
        }
      });
    }

    // La pantalla sola: Inicio se prueba aparte.
    for (final width in const [320.0, 390.0]) {
      testWidgets(
        'con letra grande (1,5) a ${width.toInt()} px no se desborda',
        (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = 1.5;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          phone(tester, Size(width, 2400));
          await pumpPage(tester, instant);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expectTableOf(tester, 'primera');

          for (final serie in ['honor', 'senior']) {
            await pickSerie(tester, serie);
            expect(tester.takeException(), isNull);
            expectTableOf(tester, serie);
          }
        },
      );
    }

    // Un nombre con una palabra que no cabe ("Ferrobadminton" en una tabla
    // angosta) se achica, sin bajar del 70 %, en vez de cortarse.
    testWidgets('el nombre que no cabe se achica a 320 px', (tester) async {
      int longestWord(Club c) => c.name
          .split(' ')
          .map((w) => w.length)
          .reduce((x, y) => x > y ? x : y);
      final longest =
          (data.clubs.toList()
                ..sort((a, b) => longestWord(b).compareTo(longestWord(a))))
              .first;
      final short =
          (data.clubs.toList()
                ..sort((a, b) => longestWord(a).compareTo(longestWord(b))))
              .first;
      phone(tester, const Size(320, 2000));
      await pumpPage(tester, instant);
      await tester.pumpAndSettle();
      final serie = data.series.firstWhere(
        (s) =>
            longest.seriesIds.contains(s.id) && short.seriesIds.contains(s.id),
      );
      await pickSerie(tester, serie.id);

      RenderParagraph nameOf(Club club) => tester.renderObject(
        find.descendant(of: rowOf(club.id), matching: find.text(club.name)),
      );

      final paragraph = nameOf(longest);
      final style = (paragraph.text as TextSpan).style!;
      expect(style.fontSize, lessThan(13));
      expect(style.fontSize, greaterThanOrEqualTo(13 * kMinNameScale));
      var fits = true;
      for (final word in longest.name.split(' ')) {
        final painter = TextPainter(
          text: TextSpan(text: word, style: style),
          textDirection: TextDirection.ltr,
          textScaler: paragraph.textScaler,
        )..layout();
        if (painter.width > paragraph.constraints.maxWidth + 0.01) fits = false;
        painter.dispose();
      }
      // Cabe; si ni al 70 % cabe (letra de prueba, más ancha que
      // Montserrat), queda en el mínimo.
      expect(fits || style.fontSize == 13 * kMinNameScale, isTrue);

      // Un nombre corto conserva el tamaño del mockup.
      expect((nameOf(short).text as TextSpan).style!.fontSize, 13);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('modo oscuro: encabezado negro, club propio y sin errores', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'session_kind': 'visitor',
      'session_club': 'bo',
      'appearance': 'dark',
    });
    phone(tester, tall);
    await openTabla(tester);

    final context = tester.element(rows.first);
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(tester.takeException(), isNull);

    // El encabezado sigue negro para que "PTS" en amarillo se lea.
    final head = find.ancestor(
      of: find.descendant(of: page, matching: find.text('CLUB')),
      matching: find.byWidgetPredicate(
        (w) => w is Container && w.color == AppColors.dark.header,
      ),
    );
    expect(head, findsOneWidget);
    final pts = tester.widget<Text>(
      find.descendant(of: page, matching: find.text('PTS')),
    );
    expect(pts.style!.color, AppColors.dark.brand);

    expect(ownRowsIn(rowOf('bo'), AppColors.dark), findsOneWidget);
    expect(ownRowsIn(rows, AppColors.dark), findsOneWidget);
    expectTableOf(tester, 'primera');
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
