import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/core/session.dart';
import 'package:anfa_chiguayante/core/theme.dart';
import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/league_repository.dart';
import 'package:anfa_chiguayante/data/league_scope.dart';
import 'package:anfa_chiguayante/features/partido/partido_page.dart';
import 'package:anfa_chiguayante/features/partidos/partidos_page.dart';
import 'package:anfa_chiguayante/shared/app_bottom_nav.dart';
import 'package:anfa_chiguayante/shared/pill_chips.dart';
import 'package:anfa_chiguayante/shared/skeleton.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Etapa 3: pantalla Partidos (fixture).
void main() {
  // Los valores esperados se calculan con los mismos datos de muestra.
  final data = LeagueData.fromJson(
    jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  final next = data.round(data.nextRound)!;
  String clubName(String id) => data.club(id)!.name;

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

  // Pantalla alta: todas las tarjetas de la fecha quedan construidas.
  const tall = Size(390, 2000);

  Future<void> openPartidos(WidgetTester tester) async {
    await pumpApp(tester);
    await tester.tap(find.descendant(
      of: find.byType(AppBottomNav),
      matching: find.text('Partidos'),
    ));
    await tester.pumpAndSettle();
  }

  final page = find.byType(PartidosPage);

  // Tarjetas de partido (su etiqueta accesible es "hora. local contra visita").
  final cards = find.descendant(
    of: page,
    matching: find.byWidgetPredicate((w) =>
        w is Semantics &&
        w.properties.button == true &&
        (w.properties.label?.contains(' contra ') ?? false)),
  );

  Finder cardOf(String clubId) =>
      find.ancestor(of: find.text(clubName(clubId)), matching: cards);

  Finder stripeIn(Finder card) => find.descendant(
        of: card,
        matching: find.byWidgetPredicate(
            (w) => w is ColoredBox && w.color == AppColors.light.brand),
      );

  // Todas las franjas amarillas de club propio en la pantalla.
  final stripes = stripeIn(cards);

  Finder turnoCard() => find.ancestor(
        of: find.text('TURNO DE LA FECHA'),
        matching: find.byType(Container),
      ).first;

  String selectedSerie(WidgetTester tester) => tester
      .widget<PillChips>(find.descendant(of: page, matching: find.byType(PillChips)))
      .selected;

  final listScroll = find.descendant(
    of: page,
    matching: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down),
  );

  String dayHeader(DateTime d) => PartidosPage.dayLabel(d).toUpperCase();

  testWidgets('abre en la próxima fecha con turno, días y partidos',
      (tester) async {
    visitor('bo');
    phone(tester, tall);
    await openPartidos(tester);

    expect(find.descendant(of: page, matching: find.text('Partidos')),
        findsOneWidget);
    expect(selectedSerie(tester), 'Primera');
    expect(find.text('Fecha ${next.number}'), findsOneWidget);
    expect(find.text(PartidosPage.roundDates(next)), findsOneWidget);

    // Turno de la fecha.
    expect(
      find.descendant(
          of: turnoCard(), matching: find.text(clubName(next.turnoClubId!))),
      findsOneWidget,
    );
    expect(find.text('Descansa y anota los resultados'), findsOneWidget);

    // Cabeceras de día con texto y fecha.
    expect(find.text(dayHeader(next.saturday)), findsOneWidget);
    expect(find.text(dayHeader(next.sunday)), findsOneWidget);

    // Todos los partidos de la fecha, con hora y cancha dentro de su tarjeta.
    final fixture = data.fixture(next.number, 'primera');
    expect(cards, findsNWidgets(fixture.length));
    for (final m in fixture) {
      final card = cardOf(m.homeId);
      expect(find.descendant(of: card, matching: find.text(clubName(m.awayId))),
          findsOneWidget);
      expect(find.descendant(of: card, matching: find.text(m.time)),
          findsOneWidget);
      expect(find.descendant(of: card, matching: find.text(m.field)),
          findsOneWidget);
    }

    // El club en turno descansa: no aparece en ninguna tarjeta.
    expect(cardOf(next.turnoClubId!), findsNothing);
  });

  testWidgets('los partidos del sábado van bajo su cabecera y antes que los '
      'del domingo', (tester) async {
    visitor('bo');
    phone(tester, tall);
    await openPartidos(tester);

    final satY = tester.getTopLeft(find.text(dayHeader(next.saturday))).dy;
    final sunY = tester.getTopLeft(find.text(dayHeader(next.sunday))).dy;
    for (final m in data.fixture(next.number, 'primera')) {
      final y = tester.getTopLeft(cardOf(m.homeId)).dy;
      if (m.saturday) {
        expect(y, inExclusiveRange(satY, sunY), reason: m.id);
      } else {
        expect(y, greaterThan(sunY), reason: m.id);
      }
    }
  });

  testWidgets('la cabecera del día queda fija al desplazar', (tester) async {
    visitor('bo');
    phone(tester, const Size(390, 600));
    await openPartidos(tester);

    final sat = find.text(dayHeader(next.saturday));
    final sun = find.text(dayHeader(next.sunday));
    final position = tester.state<ScrollableState>(listScroll).position;
    double viewportTop() => tester.getTopLeft(listScroll).dy;
    double headerTop(Finder label) => tester
        .getTopLeft(find
            .ancestor(of: label, matching: find.byType(Container))
            .first)
        .dy;

    // Antes de desplazar, el sábado está más abajo que la tarjeta del turno.
    expect(headerTop(sat), greaterThan(viewportTop()));

    // A mitad del sábado su cabecera sigue arriba.
    position.jumpTo(tester.getTopLeft(sat).dy - viewportTop() + 200);
    await tester.pump();
    expect(headerTop(sat), moreOrLessEquals(viewportTop()));
    expect(headerTop(sun), greaterThan(viewportTop()));

    // Con los partidos del domingo, la del domingo empuja a la del sábado.
    position.jumpTo(position.pixels + headerTop(sun) - viewportTop() + 80);
    await tester.pump();
    expect(headerTop(sun), moreOrLessEquals(viewportTop()));
    // La del sábado salió de la vista: sigue en el árbol, por encima.
    expect(sat, findsNothing);
    final satAll = find.text(dayHeader(next.saturday), skipOffstage: false);
    expect(satAll, findsOneWidget);
    expect(tester.getBottomLeft(satAll).dy, lessThanOrEqualTo(viewportTop()));
  });

  testWidgets('cambiar de serie muestra su fixture', (tester) async {
    visitor('bo');
    phone(tester, tall);
    await openPartidos(tester);

    final honor = data.serie('honor')!;
    await tester.tap(find.descendant(of: page, matching: find.text(honor.name)));
    await tester.pumpAndSettle();

    expect(selectedSerie(tester), honor.name);
    final fixture = data.fixture(next.number, 'honor');
    expect(fixture.length, lessThan(8));
    expect(cards, findsNWidgets(fixture.length));
    for (final m in fixture) {
      expect(cardOf(m.homeId), findsOneWidget, reason: m.id);
    }
    // El turno es el mismo en todas las series.
    expect(
      find.descendant(
          of: turnoCard(), matching: find.text(clubName(next.turnoClubId!))),
      findsOneWidget,
    );
  });

  testWidgets('las flechas cambian de fecha y muestran los suspendidos',
      (tester) async {
    visitor('bo');
    phone(tester, tall);
    await openPartidos(tester);

    await tester.tap(find.bySemanticsLabel('Fecha anterior'));
    await tester.pumpAndSettle();
    final round = data.round(data.currentRound)!;
    expect(find.text('Fecha ${round.number}'), findsOneWidget);
    expect(
      find.descendant(
          of: turnoCard(), matching: find.text(clubName(round.turnoClubId!))),
      findsOneWidget,
    );

    final suspended = data
        .fixture(round.number, 'primera')
        .where((m) => m.status == MatchStatus.suspended)
        .toList();
    expect(suspended, isNotEmpty);
    expect(find.descendant(of: page, matching: find.text('Suspendido')),
        findsNWidgets(suspended.length));
    for (final m in suspended) {
      expect(
          find.descendant(
              of: cardOf(m.homeId), matching: find.text('Suspendido')),
          findsOneWidget);
    }

    await tester.tap(find.bySemanticsLabel('Fecha siguiente'));
    await tester.pumpAndSettle();
    expect(find.text('Fecha ${next.number}'), findsOneWidget);
    expect(find.descendant(of: page, matching: find.text('Suspendido')),
        findsNothing);
  });

  testWidgets('la última fecha: sin flecha siguiente y turno por asignar',
      (tester) async {
    visitor('bo');
    phone(tester, tall);
    await openPartidos(tester);

    final last = data.rounds.last;
    expect(last.turnoClubId, isNull);
    for (var n = next.number; n < last.number; n++) {
      await tester.tap(find.bySemanticsLabel('Fecha siguiente'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Fecha ${last.number}'), findsOneWidget);
    expect(find.descendant(of: turnoCard(), matching: find.text('Por asignar')),
        findsOneWidget);
    expect(find.text('Descansa y anota los resultados'), findsNothing);

    // La flecha queda deshabilitada.
    await tester.tap(find.bySemanticsLabel('Fecha siguiente'));
    await tester.pumpAndSettle();
    expect(find.text('Fecha ${last.number}'), findsOneWidget);
  });

  group('perfiles', () {
    testWidgets('visitante con club: solo su partido lleva la franja',
        (tester) async {
      visitor('bo');
      phone(tester, tall);
      await openPartidos(tester);

      expect(stripeIn(cardOf('bo')), findsOneWidget);
      expect(stripes, findsOneWidget);
    });

    testWidgets('visitante sin club: Primera y sin franjas', (tester) async {
      visitor();
      phone(tester, tall);
      await openPartidos(tester);

      expect(selectedSerie(tester), 'Primera');
      expect(cards, findsNWidgets(data.fixture(next.number, 'primera').length));
      expect(stripes, findsNothing);
    });

    testWidgets('suscriptor: abre en su serie con su club marcado',
        (tester) async {
      account('suscriptor');
      phone(tester, tall);
      await openPartidos(tester);

      final player = data.player(testAccount('suscriptor')['jugador'] as String)!;
      expect(selectedSerie(tester), data.serie(player.serieId)!.name);
      expect(stripeIn(cardOf(player.clubId)), findsOneWidget);
      expect(stripes, findsOneWidget);
    });

    testWidgets('jugador sin suscripción: su serie y su club', (tester) async {
      account('jugador');
      phone(tester, tall);
      await openPartidos(tester);

      final player = data.player(testAccount('jugador')['jugador'] as String)!;
      expect(selectedSerie(tester), data.serie(player.serieId)!.name);
      expect(stripeIn(cardOf(player.clubId)), findsOneWidget);
    });

    testWidgets('turno: su club marcado y el turno de la fecha',
        (tester) async {
      account('turno');
      phone(tester, tall);
      await openPartidos(tester);

      final clubId = testAccount('turno')['club'] as String;
      expect(selectedSerie(tester), 'Primera');
      expect(stripeIn(cardOf(clubId)), findsOneWidget);
      expect(find.text('TURNO DE LA FECHA'), findsOneWidget);
    });

    testWidgets('administrador: sin club propio, sin franjas', (tester) async {
      account('admin');
      phone(tester, tall);
      await openPartidos(tester);

      expect(selectedSerie(tester), 'Primera');
      expect(cards, findsWidgets);
      expect(stripes, findsNothing);
    });
  });

  testWidgets('tocar un partido abre "Detalle del partido"', (tester) async {
    visitor('bo');
    phone(tester);
    await openPartidos(tester);

    await tester.tap(cards.first);
    await tester.pumpAndSettle();
    final detail = find.byType(PartidoPage);
    expect(detail, findsOneWidget);
    expect(tester.widget<PartidoPage>(detail).match.id,
        data.fixture(next.number, 'primera').first.id);

    await tester.tap(find.bySemanticsLabel('Volver a partidos'));
    await tester.pumpAndSettle();
    expect(find.text('Fecha ${next.number}'), findsOneWidget);
  });

  testWidgets('"Buscar equipo" avisa que llega pronto', (tester) async {
    visitor('bo');
    phone(tester);
    await openPartidos(tester);

    await tester.tap(find.bySemanticsLabel('Buscar equipo'));
    await tester.pump();
    expect(find.text('La búsqueda de equipos estará disponible pronto.'),
        findsOneWidget);
  });

  group('carga, error y vacío', () {
    // La pantalla sola, con un repositorio cuyo fixture controla la prueba.
    Future<void> pumpPage(WidgetTester tester, FixtureRequest onFixture) async {
      SharedPreferences.setMockInitialValues({});
      final session = SessionController();
      // La sesión queda puesta al instante; el guardado termina después.
      unawaited(session.enterAsVisitor('bo'));
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: SessionScope(
            controller: session,
            child: LeagueScope(
              data: data,
              repository: _TestRepository(data, onFixture),
              child: const Scaffold(body: PartidosPage()),
            ),
          ),
        ),
      );
    }

    // Repositorio lento: cada pedido queda pendiente hasta que la prueba lo
    // responde.
    final pending = <(int, String, Completer<List<Match>>)>[];
    Future<List<Match>> slow(int round, String serieId) {
      final c = Completer<List<Match>>();
      pending.add((round, serieId, c));
      return c.future;
    }

    void answer(int index) {
      final (round, serieId, c) = pending[index];
      c.complete(data.fixture(round, serieId));
    }

    setUp(pending.clear);

    final skeleton = find.byType(Skeleton);

    testWidgets('muestra el esqueleto mientras llega el fixture',
        (tester) async {
      phone(tester, tall);
      await pumpPage(tester, slow);
      await tester.pump();

      expect(skeleton, findsOneWidget);
      expect(cards, findsNothing);
      // Lo que ya se conoce se ve: serie, fecha y turno.
      expect(find.text('Fecha ${next.number}'), findsOneWidget);
      expect(find.text('TURNO DE LA FECHA'), findsOneWidget);
      expect(pending.single.$1, next.number);
      expect(pending.single.$2, 'primera');

      answer(0);
      await tester.pumpAndSettle();
      expect(skeleton, findsNothing);
      expect(cards, findsNWidgets(data.fixture(next.number, 'primera').length));
    });

    testWidgets('el esqueleto vuelve al cambiar de serie y de fecha',
        (tester) async {
      phone(tester, tall);
      await pumpPage(tester, slow);
      answer(0);
      await tester.pumpAndSettle();
      expect(skeleton, findsNothing);

      await tester.tap(find.text('Honor'));
      await tester.pump();
      expect(skeleton, findsOneWidget);
      expect(cards, findsNothing);
      answer(1);
      await tester.pumpAndSettle();
      expect(cards, findsNWidgets(data.fixture(next.number, 'honor').length));

      await tester.tap(find.bySemanticsLabel('Fecha anterior'));
      await tester.pump();
      expect(skeleton, findsOneWidget);
      expect(cards, findsNothing);
      expect(pending[2].$1, next.number - 1);
      answer(2);
      await tester.pumpAndSettle();
      expect(skeleton, findsNothing);
      expect(cards,
          findsNWidgets(data.fixture(next.number - 1, 'honor').length));
    });

    testWidgets('descarta la respuesta vieja al cambiar de serie',
        (tester) async {
      phone(tester, tall);
      await pumpPage(tester, slow);
      await tester.pump();

      // Primera queda pendiente y se elige Honor.
      await tester.tap(find.text('Honor'));
      await tester.pump();
      expect(pending.map((p) => p.$2), ['primera', 'honor']);

      // La vieja llega antes que la nueva: se ignora.
      answer(0);
      await tester.pump();
      expect(skeleton, findsOneWidget);
      expect(cards, findsNothing);

      answer(1);
      await tester.pumpAndSettle();
      final honor = data.fixture(next.number, 'honor');
      expect(cards, findsNWidgets(honor.length));
      for (final m in honor) {
        expect(cardOf(m.homeId), findsOneWidget, reason: m.id);
      }
    });

    testWidgets('descarta la respuesta vieja al cambiar de fecha',
        (tester) async {
      phone(tester, tall);
      await pumpPage(tester, slow);
      await tester.pump();

      await tester.tap(find.bySemanticsLabel('Fecha anterior'));
      await tester.pump();
      expect(pending.map((p) => p.$1), [next.number, next.number - 1]);

      // La nueva llega primero y la vieja después: se queda la nueva.
      answer(1);
      await tester.pumpAndSettle();
      answer(0);
      await tester.pumpAndSettle();

      final previous = data.fixture(next.number - 1, 'primera');
      expect(find.text('Fecha ${next.number - 1}'), findsOneWidget);
      expect(cards, findsNWidgets(previous.length));
      for (final m in previous) {
        expect(cardOf(m.homeId), findsOneWidget, reason: m.id);
      }
      // La fecha en carga tiene un suspendido; la próxima, ninguno.
      expect(find.descendant(of: page, matching: find.text('Suspendido')),
          findsWidgets);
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

      expect(find.text('No pudimos cargar los partidos.'), findsOneWidget);
      expect(cards, findsNothing);

      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('No pudimos cargar los partidos.'), findsNothing);
      expect(cards, findsWidgets);
    });

    testWidgets('un error al pedir el fixture también se avisa',
        (tester) async {
      phone(tester);
      await pumpPage(tester, (r, s) => throw StateError('sin repositorio'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('No pudimos cargar los partidos.'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
    });

    testWidgets('fecha sin partidos en la serie', (tester) async {
      phone(tester);
      await pumpPage(tester, (r, s) => SynchronousFuture(const []));
      await tester.pumpAndSettle();

      expect(find.text('No hay partidos de Primera en la fecha ${next.number}.'),
          findsOneWidget);
      expect(find.text(dayHeader(next.saturday)), findsNothing);
    });
  });

  group('lógica de Partidos', () {
    test('fechas de la jornada', () {
      expect(PartidosPage.roundDates(next), 'Sáb 14 y dom 15 de noviembre');
      final split = Round(
        number: 99,
        saturday: DateTime(2026, 10, 31),
        sunday: DateTime(2026, 11, 1),
        restingClubId: 'bo',
      );
      expect(PartidosPage.roundDates(split),
          'Sáb 31 de octubre y dom 1 de noviembre');
      expect(PartidosPage.dayLabel(DateTime(2026, 11, 14)),
          'Sábado 14 de noviembre');
      expect(PartidosPage.dayLabel(DateTime(2026, 11, 15)),
          'Domingo 15 de noviembre');
    });

    // Copia de los datos con otra fecha en carga y otras fechas.
    LeagueData variant({int? currentRound, List<Round>? rounds}) => LeagueData(
          season: data.season,
          validatedRounds: data.validatedRounds,
          currentRound: currentRound ?? data.currentRound,
          series: data.series,
          clubs: data.clubs,
          rounds: rounds ?? data.rounds,
          matches: data.matches,
          players: data.players,
          news: data.news,
          documents: data.documents,
          users: data.users,
        );

    test('abre en la próxima fecha', () {
      expect(PartidosPage.initialRound(data), data.nextRound);
    });

    test('con la temporada terminada abre en la última fecha', () {
      final last = data.rounds.last.number;
      expect(PartidosPage.initialRound(variant(currentRound: last)), last);
      // Antes de empezar, la primera.
      expect(PartidosPage.initialRound(variant(currentRound: 0)), 1);
    });

    test('las flechas van a la fecha que exista', () {
      final sparse = variant(
        currentRound: 1,
        rounds: [
          for (final r in data.rounds)
            if ({1, 3, 7}.contains(r.number)) r,
        ],
      );
      expect(PartidosPage.initialRound(sparse), 3);
      expect(PartidosPage.previousRound(sparse, 7), 3);
      expect(PartidosPage.previousRound(sparse, 3), 1);
      expect(PartidosPage.previousRound(sparse, 1), isNull);
      expect(PartidosPage.followingRound(sparse, 1), 3);
      expect(PartidosPage.followingRound(sparse, 3), 7);
      expect(PartidosPage.followingRound(sparse, 7), isNull);
    });

    test('las horas se comparan por minutos', () {
      expect(LeagueData.minutesOf('9:30'),
          lessThan(LeagueData.minutesOf('10:00')));
      expect(LeagueData.minutesOf('15:30'), 15 * 60 + 30);
      expect(LeagueData.minutesOf('sin hora'), 24 * 60);
    });

    test('fixture: sábado antes que domingo y por hora', () {
      for (final serie in data.series) {
        final list = data.fixture(next.number, serie.id);
        final firstSunday = list.indexWhere((m) => !m.saturday);
        if (firstSunday >= 0) {
          expect(list.skip(firstSunday).every((m) => !m.saturday), isTrue);
        }
        for (var i = 1; i < list.length; i++) {
          if (list[i].saturday == list[i - 1].saturday) {
            expect(list[i].time.compareTo(list[i - 1].time),
                greaterThanOrEqualTo(0));
          }
        }
        expect(list.toSet(),
            data.matchesOf(round: next.number, serieId: serie.id).toSet());
      }
    });
  });

  for (final size in const [Size(320, 640), Size(1280, 800)]) {
    testWidgets('sin desbordes a ${size.width.toInt()} px', (tester) async {
      visitor('bo');
      phone(tester, size);
      await openPartidos(tester);
      expect(tester.takeException(), isNull);

      // Fecha en carga: con un suspendido (la etiqueta más ancha).
      await tester.tap(find.bySemanticsLabel('Fecha anterior'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.drag(listScroll, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      if (size.width > 640) {
        expect(tester.getSize(cards.first).width,
            lessThanOrEqualTo(PartidosPage.maxContentWidth));
      }
    });
  }

  testWidgets('modo oscuro sin errores', (tester) async {
    SharedPreferences.setMockInitialValues({
      'session_kind': 'visitor',
      'session_club': 'bo',
      'appearance': 'dark',
    });
    phone(tester);
    await openPartidos(tester);

    final context = tester.element(find.text('TURNO DE LA FECHA'));
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(tester.takeException(), isNull);

    // La tarjeta del turno usa la "tarjeta negra" oscura, con borde.
    final turno =
        tester.widget<Container>(turnoCard()).decoration! as BoxDecoration;
    expect(turno.color, AppColors.dark.blackCard);
    expect((turno.border! as Border).top.color, AppColors.dark.blackCardBorder);

    await tester.drag(listScroll, const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

typedef FixtureRequest = Future<List<Match>> Function(int round, String serieId);

/// Repositorio de prueba: los datos de muestra y un fixture a pedido.
class _TestRepository implements LeagueRepository {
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
}
