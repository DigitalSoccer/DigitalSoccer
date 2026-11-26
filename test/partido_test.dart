import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/core/theme.dart';
import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/league_repository.dart';
import 'package:anfa_chiguayante/data/league_scope.dart';
import 'package:anfa_chiguayante/features/partido/partido_page.dart';
import 'package:anfa_chiguayante/features/partidos/partidos_page.dart';
import 'package:anfa_chiguayante/shared/app_bottom_nav.dart';
import 'package:anfa_chiguayante/shared/date_format.dart';
import 'package:anfa_chiguayante/shared/striped_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Etapa 3: pantalla Detalle del partido.
void main() {
  // Los valores esperados se calculan con los mismos datos de muestra.
  final data = LeagueData.fromJson(
    jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  String clubName(String id) => data.club(id)!.name;

  // Con la letra real (no la de prueba, de glifos cuadrados), para medir los
  // nombres como en el teléfono.
  setUpAll(() async {
    final loader = FontLoader(AppFonts.family);
    for (final w in ['Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
      final bytes = File(
        'assets/fonts/montserrat/Montserrat-$w.ttf',
      ).readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  });

  Match first(bool Function(Match m) test) => data.matches.firstWhere(test);
  bool hasEvent(Match m, EventType t) => m.events.any((e) => e.type == t);

  // Un partido de cada estado de los datos.
  final finished = first(
    (m) =>
        m.status == MatchStatus.finished &&
        m.serieId == 'primera' &&
        hasEvent(m, EventType.goal) &&
        hasEvent(m, EventType.yellow) &&
        hasEvent(m, EventType.red),
  );
  final goalless = first(
    (m) => m.status == MatchStatus.finished && m.events.isEmpty,
  );
  final toValidate = first((m) => m.status == MatchStatus.pendingValidation);
  final pendingReport = first((m) => m.status == MatchStatus.pendingReport);
  final suspended = first((m) => m.status == MatchStatus.suspended);
  final scheduled = first((m) => m.status == MatchStatus.scheduled);

  // El partido con más eventos (el resumen y las alineaciones más largos).
  final busiest = ([
    ...data.matches,
  ]..sort((a, b) => b.events.length.compareTo(a.events.length))).first;

  void visitor([String? clubId]) => SharedPreferences.setMockInitialValues({
    'session_kind': 'visitor',
    'session_club': ?clubId,
  });

  void account(String profile) => SharedPreferences.setMockInitialValues({
    'session_kind': 'account',
    'session_rut': testAccount(profile)['rut'] as String,
  });

  final detail = find.byType(PartidoPage);
  final header = find.descendant(
    of: detail,
    matching: find.byType(StripedHeader),
  );
  Finder zone(String key) =>
      find.descendant(of: detail, matching: find.byKey(ValueKey(key)));
  final summary = zone('resumen');
  final cardsZone = zone('tarjetas');
  final refereeZone = zone('arbitro');
  final homeLineup = zone('alineacion-local');
  final awayLineup = zone('alineacion-visita');

  Finder semantics(Finder of, String label) => find.descendant(
    of: of,
    matching: find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.label == label,
    ),
  );

  final partidosTab = find.descendant(
    of: find.byType(AppBottomNav),
    matching: find.text('Partidos'),
  );

  Future<void> openPartidos(WidgetTester tester) async {
    await pumpApp(tester);
    await tester.tap(partidosTab);
    await tester.pumpAndSettle();
  }

  /// Abre el detalle de [match] desde Partidos (por el único punto de
  /// navegación, `openMatchDetail`).
  Future<void> openDetail(WidgetTester tester, Match match) async {
    await openPartidos(tester);
    openMatchDetail(tester.element(find.byType(PartidosPage)), match);
    await tester.pumpAndSettle();
  }

  Future<void> showLineups(WidgetTester tester) async {
    await tester.tap(
      find.descendant(of: detail, matching: find.text('Alineaciones')),
    );
    await tester.pumpAndSettle();
  }

  // Tarjetas de partido de Partidos ("hora. local contra visita").
  final matchCards = find.descendant(
    of: find.byType(PartidosPage),
    matching: find.byWidgetPredicate(
      (w) =>
          w is Semantics &&
          w.properties.button == true &&
          (w.properties.label?.contains(' contra ') ?? false),
    ),
  );

  group('estados del partido', () {
    testWidgets('finalizado: marcador, resumen, tarjetas y árbitro', (
      tester,
    ) async {
      visitor('bo');
      phone(tester, const Size(390, 2000));
      await openDetail(tester, finished);

      final round = data.round(finished.round)!;
      // Cabecera.
      expect(
        find.descendant(
          of: header,
          matching: find.text('Fecha ${finished.round} · Primera'),
        ),
        findsOneWidget,
      );
      for (final id in [finished.homeId, finished.awayId]) {
        expect(
          find.descendant(of: header, matching: find.text(clubName(id))),
          findsOneWidget,
        );
      }
      expect(
        find.descendant(
          of: header,
          matching: find.text('${finished.homeGoals} – ${finished.awayGoals}'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: header, matching: find.text('FINALIZADO')),
        findsOneWidget,
      );
      final date = finished.saturday ? round.saturday : round.sunday;
      expect(
        find.descendant(
          of: header,
          matching: find.text(
            '${shortDate(date)} · ${finished.time} · ${finished.field}',
          ),
        ),
        findsOneWidget,
      );

      // Resumen: cada gol y tarjeta con su minuto, jugador y club.
      for (final e in finished.events) {
        final player = data.player(e.playerId)!;
        expect(
          find.descendant(of: summary, matching: find.text("${e.minute}'")),
          findsWidgets,
        );
        expect(
          find.descendant(
            of: summary,
            matching: find.text('${player.name} · ${clubName(player.clubId)}'),
          ),
          findsWidgets,
        );
      }
      int count(EventType t) =>
          finished.events.where((e) => e.type == t).length;
      expect(
        find.descendant(of: summary, matching: find.text('Gol')),
        findsNWidgets(count(EventType.goal)),
      );
      expect(
        find.descendant(of: summary, matching: find.text('Tarjeta amarilla')),
        findsNWidgets(count(EventType.yellow)),
      );
      expect(
        find.descendant(of: summary, matching: find.text('Tarjeta roja')),
        findsNWidgets(count(EventType.red)),
      );

      // El ícono de cada fila no se anuncia: la fila ya lo dice.
      for (final label in ['Gol', 'Tarjeta amarilla', 'Tarjeta roja']) {
        expect(semantics(summary, label), findsNothing);
      }

      // "TARJETAS" y "ÁRBITRO" con el espaciado del mockup (0,08em).
      for (final (zone, label) in [
        (cardsZone, 'TARJETAS'),
        (refereeZone, 'ÁRBITRO'),
      ]) {
        final text = tester.widget<Text>(
          find.descendant(of: zone, matching: find.text(label)),
        );
        expect(text.style!.letterSpacing, 0.88);
      }

      // Totales de tarjetas, en su tarjeta.
      expect(
        semantics(cardsZone, 'Amarillas: ${count(EventType.yellow)}'),
        findsOneWidget,
      );
      expect(
        semantics(cardsZone, 'Rojas: ${count(EventType.red)}'),
        findsOneWidget,
      );

      // Árbitro y turno de la fecha.
      expect(
        find.descendant(
          of: refereeZone,
          matching: find.text(finished.referee!),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: refereeZone,
          matching: find.text('Turno: ${clubName(round.turnoClubId!)}'),
        ),
        findsOneWidget,
      );

      // Tarjetas y árbitro tienen el mismo alto (como el mockup).
      expect(
        tester.getSize(cardsZone).height,
        tester.getSize(refereeZone).height,
      );
    });

    testWidgets('finalizado: alineaciones de cada club con sus goles', (
      tester,
    ) async {
      visitor('bo');
      phone(tester, const Size(390, 2000));
      await openDetail(tester, finished);
      await showLineups(tester);

      expect(summary, findsNothing);

      // Todos los nombres sin marca o con una tarjeta cortan en el mismo
      // ancho, y la marca queda a 8 del nombre.
      for (final (card, lineup) in [
        (homeLineup, finished.homeLineup),
        (awayLineup, finished.awayLineup),
      ]) {
        final widths = <double>{};
        for (final id in lineup) {
          final own = finished.events.where((e) => e.playerId == id).toList();
          final name = find.descendant(
            of: card,
            matching: find.text(data.player(id)!.name),
          );
          if (own.isEmpty) {
            widths.add(tester.getSize(name.first).width);
          } else if (own.length == 1 && own.single.type != EventType.goal) {
            widths.add(tester.getSize(name.first).width);
            final mark = find.descendant(
              of: find.ancestor(of: name.first, matching: find.byType(Row)),
              matching: find.byWidgetPredicate(
                (w) =>
                    w is Semantics &&
                    (w.properties.label?.startsWith('Tarjeta') ?? false),
              ),
            );
            expect(
              tester.getTopLeft(mark.first).dx -
                  tester.getTopRight(name.first).dx,
              AppSpacing.sm,
            );
          }
        }
        expect(widths, hasLength(1));
      }

      for (final (card, clubId, lineup) in [
        (homeLineup, finished.homeId, finished.homeLineup),
        (awayLineup, finished.awayId, finished.awayLineup),
      ]) {
        expect(
          find.descendant(of: card, matching: find.text(clubName(clubId))),
          findsOneWidget,
        );
        for (final id in lineup) {
          final p = data.player(id)!;
          expect(
            find.descendant(of: card, matching: find.text(p.name)),
            findsWidgets,
          );
        }
        int marks(EventType t) => finished.events
            .where((e) => e.type == t && lineup.contains(e.playerId))
            .length;
        expect(semantics(card, 'Gol'), findsNWidgets(marks(EventType.goal)));
        expect(
          semantics(card, 'Tarjeta amarilla'),
          findsNWidgets(marks(EventType.yellow)),
        );
        expect(
          semantics(card, 'Tarjeta roja'),
          findsNWidgets(marks(EventType.red)),
        );
      }

      // Vuelve al resumen.
      await tester.tap(
        find.descendant(of: detail, matching: find.text('Resumen')),
      );
      await tester.pumpAndSettle();
      expect(summary, findsOneWidget);
      expect(homeLineup, findsNothing);
    });

    testWidgets('finalizado sin goles ni tarjetas', (tester) async {
      visitor('bo');
      phone(tester);
      await openDetail(tester, goalless);

      expect(
        find.descendant(of: header, matching: find.text('0 – 0')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: summary,
          matching: find.text(PartidoPage.noEventsText),
        ),
        findsOneWidget,
      );
      expect(semantics(cardsZone, 'Amarillas: 0'), findsOneWidget);
      expect(semantics(cardsZone, 'Rojas: 0'), findsOneWidget);
      expect(refereeZone, findsOneWidget);
    });

    testWidgets('por validar: muestra la papeleta con su etiqueta', (
      tester,
    ) async {
      visitor('bo');
      phone(tester);
      await openDetail(tester, toValidate);

      expect(
        find.descendant(of: header, matching: find.text('POR VALIDAR')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: header,
          matching: find.text(
            '${toValidate.homeGoals} – ${toValidate.awayGoals}',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: summary, matching: find.text('Gol')),
        findsNWidgets(
          toValidate.events.where((e) => e.type == EventType.goal).length,
        ),
      );
      expect(
        find.descendant(
          of: refereeZone,
          matching: find.text(toValidate.referee!),
        ),
        findsOneWidget,
      );
    });

    for (final (name, match, label, scoreText) in [
      ('pendiente de papeleta', pendingReport, 'PENDIENTE', '–'),
      ('suspendido', suspended, 'SUSPENDIDO', '–'),
      ('programado', scheduled, 'PROGRAMADO', scheduled.time),
    ]) {
      testWidgets('$name: sin resultado, resumen ni alineaciones', (
        tester,
      ) async {
        visitor('bo');
        phone(tester);
        await openDetail(tester, match);

        expect(
          find.descendant(of: header, matching: find.text(label)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: header, matching: find.text(scoreText)),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: summary,
            matching: find.text(PartidoPage.noReportText(match.status)),
          ),
          findsOneWidget,
        );
        // Sin papeleta no hay tarjetas ni árbitro.
        expect(cardsZone, findsNothing);
        expect(refereeZone, findsNothing);

        await showLineups(tester);
        for (final card in [homeLineup, awayLineup]) {
          expect(
            find.descendant(
              of: card,
              matching: find.text(PartidoPage.noLineupText),
            ),
            findsOneWidget,
          );
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('fecha sin turno asignado: sin la línea del turno', (
      tester,
    ) async {
      // Un partido jugado en una fecha sin turno (caso límite, armado aquí).
      final round = data.rounds.firstWhere((r) => r.turnoClubId == null);
      final match = Match(
        id: 'prueba',
        round: round.number,
        serieId: finished.serieId,
        homeId: finished.homeId,
        awayId: finished.awayId,
        saturday: true,
        time: finished.time,
        field: finished.field,
        status: MatchStatus.finished,
        homeGoals: finished.homeGoals,
        awayGoals: finished.awayGoals,
        referee: finished.referee,
        homeLineup: finished.homeLineup,
        awayLineup: finished.awayLineup,
        events: finished.events,
      );
      visitor('bo');
      phone(tester);
      await openDetail(tester, match);

      expect(
        find.descendant(
          of: refereeZone,
          matching: find.text(finished.referee!),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: refereeZone,
          matching: find.textContaining('Turno:'),
        ),
        findsNothing,
      );
    });

    testWidgets('partido con un club desconocido avisa', (tester) async {
      visitor('bo');
      phone(tester);
      await openDetail(
        tester,
        Match(
          id: 'x',
          round: scheduled.round,
          serieId: scheduled.serieId,
          homeId: 'no-existe',
          awayId: scheduled.awayId,
          saturday: true,
          time: '16:00',
          field: '',
          status: MatchStatus.scheduled,
        ),
      );
      expect(
        find.descendant(
          of: detail,
          matching: find.text('No encontramos este partido.'),
        ),
        findsOneWidget,
      );
    });
  });

  group('navegación', () {
    testWidgets('desde Partidos: tocar un partido abre su detalle y la barra '
        'sigue con Partidos activa', (tester) async {
      visitor('bo');
      phone(tester);
      await openPartidos(tester);

      final next = data.round(data.nextRound)!;
      final m = data.fixture(next.number, 'primera').first;
      await tester.tap(matchCards.first);
      await tester.pumpAndSettle();

      expect(detail, findsOneWidget);
      expect(tester.widget<PartidoPage>(detail).match.id, m.id);
      expect(
        find.descendant(
          of: header,
          matching: find.text('Fecha ${m.round} · Primera'),
        ),
        findsOneWidget,
      );
      // La barra inferior sigue a la vista, con Partidos activa.
      expect(find.byType(AppBottomNav), findsOneWidget);
      expect(
        tester.widget<AppBottomNav>(find.byType(AppBottomNav)).selectedIndex,
        1,
      );

      // "Volver a partidos".
      await tester.tap(find.bySemanticsLabel('Volver a partidos'));
      await tester.pumpAndSettle();
      expect(detail, findsNothing);
      expect(find.text('Fecha ${next.number}'), findsOneWidget);
    });

    testWidgets('desde una fecha jugada abre el resultado', (tester) async {
      visitor('bo');
      phone(tester);
      await openPartidos(tester);

      // Dos fechas atrás: la última validada.
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.bySemanticsLabel('Fecha anterior'));
        await tester.pumpAndSettle();
      }
      final m = data.fixture(data.validatedRounds, 'primera').first;
      await tester.tap(matchCards.first);
      await tester.pumpAndSettle();

      expect(tester.widget<PartidoPage>(detail).match.id, m.id);
      expect(
        find.descendant(of: header, matching: find.text('FINALIZADO')),
        findsOneWidget,
      );
    });

    testWidgets('el botón atrás del teléfono cierra el detalle', (
      tester,
    ) async {
      visitor('bo');
      phone(tester);
      await openDetail(tester, finished);
      expect(detail, findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(detail, findsNothing);
      expect(find.byType(PartidosPage), findsOneWidget);
    });

    testWidgets('tocar Partidos en la barra vuelve al fixture', (tester) async {
      visitor('bo');
      phone(tester);
      await openDetail(tester, finished);

      await tester.tap(partidosTab);
      await tester.pumpAndSettle();
      expect(detail, findsNothing);
      expect(find.byType(PartidosPage), findsOneWidget);
    });

    testWidgets('otra pestaña deja el detalle abierto en Partidos', (
      tester,
    ) async {
      visitor('bo');
      phone(tester);
      await openDetail(tester, finished);

      await tester.tap(
        find.descendant(
          of: find.byType(AppBottomNav),
          matching: find.text('Inicio'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PartidoPage, skipOffstage: true), findsNothing);

      await tester.tap(partidosTab);
      await tester.pumpAndSettle();
      expect(detail, findsOneWidget);
    });
  });

  group('navegación entre pestañas', () {
    testWidgets('el atrás del teléfono en otra pestaña no cierra el detalle '
        'oculto en Partidos', (tester) async {
      visitor('bo');
      phone(tester);
      await openDetail(tester, finished);

      await tester.tap(
        find.descendant(
          of: find.byType(AppBottomNav),
          matching: find.text('Inicio'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      await tester.tap(partidosTab);
      await tester.pumpAndSettle();
      expect(detail, findsOneWidget);
      expect(tester.widget<PartidoPage>(detail).match.id, finished.id);
    });

    testWidgets('"Ver fixture" de Inicio con un detalle abierto muestra el '
        'fixture', (tester) async {
      visitor('bo');
      phone(tester);
      await openDetail(tester, finished);

      await tester.tap(
        find.descendant(
          of: find.byType(AppBottomNav),
          matching: find.text('Inicio'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver fixture →'));
      await tester.pumpAndSettle();

      expect(
        tester.widget<AppBottomNav>(find.byType(AppBottomNav)).selectedIndex,
        1,
      );
      expect(detail, findsNothing);
      expect(find.byType(PartidosPage), findsOneWidget);
    });
  });

  group('perfiles', () {
    for (final (name, setUpProfile) in <(String, void Function())>[
      ('visitante con club', () => visitor('bo')),
      ('visitante sin club', visitor),
      ('jugador sin suscripción', () => account('jugador')),
      ('suscriptor', () => account('suscriptor')),
      ('turno', () => account('turno')),
      ('administrador', () => account('admin')),
    ]) {
      testWidgets('$name: ve el mismo detalle', (tester) async {
        setUpProfile();
        phone(tester, const Size(390, 2000));
        await openDetail(tester, finished);

        expect(
          find.descendant(
            of: header,
            matching: find.text(
              '${finished.homeGoals} – ${finished.awayGoals}',
            ),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: summary, matching: find.text('Gol')),
          findsWidgets,
        );
        expect(
          find.descendant(
            of: refereeZone,
            matching: find.text(finished.referee!),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('lógica', () {
    test('etiquetas y marcador según el estado', () {
      expect(PartidoPage.statusLabel(MatchStatus.finished), 'FINALIZADO');
      expect(PartidoPage.hasReport(finished), isTrue);
      expect(PartidoPage.hasReport(toValidate), isTrue);
      for (final m in [pendingReport, suspended, scheduled]) {
        expect(PartidoPage.hasReport(m), isFalse);
      }
      expect(
        PartidoPage.scoreText(finished),
        '${finished.homeGoals} – ${finished.awayGoals}',
      );
      expect(PartidoPage.scoreText(scheduled), scheduled.time);
      expect(PartidoPage.scoreText(suspended), '–');
    });

    test('línea de día, hora y cancha', () {
      final round = data.round(scheduled.round)!;
      final date = scheduled.saturday ? round.saturday : round.sunday;
      expect(
        PartidoPage.infoLine(scheduled, round),
        '${shortDate(date)} · ${scheduled.time} · ${scheduled.field}',
      );
      expect(
        PartidoPage.infoLine(scheduled, null),
        '${scheduled.time} · ${scheduled.field}',
      );
    });
  });

  for (final size in const [Size(320, 640), Size(1280, 800)]) {
    testWidgets('sin desbordes a ${size.width.toInt()} px', (tester) async {
      visitor('bo');
      phone(tester, size);
      await openDetail(tester, busiest);
      expect(tester.takeException(), isNull);

      // El marcador y la etiqueta se ven enteros (no se cortan) y quedan
      // entre los dos clubes.
      for (final text in [
        PartidoPage.scoreText(busiest),
        PartidoPage.statusLabel(busiest.status),
      ]) {
        final finder = find.descendant(of: header, matching: find.text(text));
        final paragraph = tester.renderObject<RenderParagraph>(finder);
        expect(
          paragraph.size.width,
          greaterThanOrEqualTo(paragraph.getMaxIntrinsicWidth(1e6) - 0.5),
        );
        final rect = tester.getRect(finder);
        final shields = find.descendant(
          of: header,
          matching: find.byWidgetPredicate(
            (w) =>
                w is Semantics &&
                (w.properties.label?.startsWith('Escudo de ') ?? false),
          ),
        );
        expect(rect.left, greaterThan(tester.getRect(shields.first).right));
        expect(rect.right, lessThan(tester.getRect(shields.last).left));
      }

      final scroll = find.descendant(
        of: detail,
        matching: find.byType(Scrollable),
      );
      await tester.drag(scroll, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.drag(scroll, const Offset(0, 3000));
      await tester.pumpAndSettle();
      await showLineups(tester);
      expect(tester.takeException(), isNull);
      await tester.drag(scroll, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      if (size.width > PartidoPage.maxContentWidth) {
        final left = tester.getTopLeft(homeLineup).dx;
        final right = tester.getTopRight(awayLineup).dx;
        expect(right - left, lessThanOrEqualTo(PartidoPage.maxContentWidth));
      }
    });
  }

  // El club con la palabra más larga ("Ferrobadminton") no cabe en los 100
  // del mockup: su nombre se achica para no cortar la palabra.
  final longestWord =
      (data.clubs
              .expand((c) => [for (final w in c.name.split(' ')) (c, w)])
              .toList()
            ..sort((a, b) => b.$2.length.compareTo(a.$2.length)))
          .first;
  final longMatch = first(
    (m) => m.status == MatchStatus.finished && m.involves(longestWord.$1.id),
  );
  for (final width in const [320.0, 390.0]) {
    testWidgets('${longestWord.$1.name} no se corta a ${width.toInt()} px', (
      tester,
    ) async {
      visitor('bo');
      phone(tester, Size(width, 844));
      await openDetail(tester, longMatch);

      final name = find.descendant(
        of: header,
        matching: find.text(longestWord.$1.name),
      );
      final paragraph = tester.renderObject<RenderParagraph>(name);
      final style = (paragraph.text as TextSpan).style;
      for (final word in longestWord.$1.name.split(' ')) {
        final painter = TextPainter(
          text: TextSpan(text: word, style: style),
          textDirection: TextDirection.ltr,
          textScaler: paragraph.textScaler,
        )..layout();
        expect(
          painter.width,
          lessThanOrEqualTo(paragraph.constraints.maxWidth + 0.01),
        );
        painter.dispose();
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('con letra grande (1,5) el nombre conserva la escala', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    phone(tester, const Size(390, 1600));
    // La pantalla sola (la barra inferior se prueba aparte).
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: LeagueScope(
          data: data,
          repository: SampleLeagueRepository(DiskBundle()),
          child: PartidoPage(match: longMatch),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    double renderedSize(String clubId) {
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: header, matching: find.text(clubName(clubId))),
      );
      final size = (paragraph.text as TextSpan).style!.fontSize!;
      return paragraph.textScaler.scale(size);
    }

    final other = longMatch.homeId == longestWord.$1.id
        ? longMatch.awayId
        : longMatch.homeId;
    // El nombre largo se achica, pero nunca bajo el 13 del diseño.
    expect(renderedSize(longestWord.$1.id), greaterThanOrEqualTo(13));
    expect(renderedSize(longestWord.$1.id), lessThan(13 * 1.5));
    // El otro club tampoco baja del tamaño del diseño.
    expect(renderedSize(other), greaterThanOrEqualTo(13));
  });

  testWidgets('modo oscuro sin errores', (tester) async {
    SharedPreferences.setMockInitialValues({
      'session_kind': 'visitor',
      'session_club': 'bo',
      'appearance': 'dark',
    });
    phone(tester, const Size(390, 2000));
    await openDetail(tester, finished);

    final context = tester.element(summary);
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(tester.takeException(), isNull);

    // La pestaña elegida va invertida con los colores oscuros.
    final selected = tester.widget<Material>(
      find
          .ancestor(
            of: find.descendant(of: detail, matching: find.text('Resumen')),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(selected.color, AppColors.dark.inverse);

    await showLineups(tester);
    expect(tester.takeException(), isNull);
  });
}
