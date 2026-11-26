import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/core/session.dart';
import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/features/inicio/inicio_page.dart';
import 'package:anfa_chiguayante/features/noticias/noticias_page.dart';
import 'package:anfa_chiguayante/features/suscripcion/suscripcion_page.dart';
import 'package:anfa_chiguayante/shared/striped_header.dart';
import 'package:anfa_chiguayante/shared/app_bottom_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Etapa 3: pantalla Inicio.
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

  // Lista vertical de Inicio (la de noticias es horizontal).
  final mainScroll = find.byType(Scrollable).first;

  int selectedTab(WidgetTester tester) =>
      tester.widget<AppBottomNav>(find.byType(AppBottomNav)).selectedIndex;

  testWidgets('el visitante con club ve su posición y sus puntos',
      (tester) async {
    visitor('bo');
    phone(tester);
    await pumpApp(tester);

    final table = data.standings('primera');
    final own = data.standingOf('primera', 'bo')!;
    final gap = table.first.points - own.points;

    expect(find.text('TU EQUIPO · PRIMERA'), findsOneWidget);
    expect(find.textContaining('${own.position}°'), findsOneWidget);
    expect(find.textContaining('de ${table.length}'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(StripedHeader),
        matching: find.text('${own.points}'),
      ),
      findsOneWidget,
    );
    expect(find.text('Puntos · a $gap del líder'), findsOneWidget);
    // Valores reales de Primera (los del mockup).
    expect(own.position, 4);
    expect(own.points, 36);
    expect(gap, 13);

    // Próximo partido de la próxima fecha.
    final match = data.nextMatch('bo', 'primera')!;
    expect(find.text('PRÓXIMO PARTIDO'), findsOneWidget);
    expect(find.text('Fecha ${data.nextRound}'), findsOneWidget);
    expect(find.text(match.time), findsOneWidget);
    expect(find.text(match.field), findsOneWidget);

    // Clasificación: los 3 primeros y el propio club.
    expect(find.text('Clasificación'), findsOneWidget);
    for (final r in [...table.take(3), own]) {
      expect(find.text(r.club.name), findsWidgets, reason: r.club.name);
    }
    expect(find.text(table[4].club.name), findsNothing);

    await tester.scrollUntilVisible(find.text('Hazte suscriptor'), 200,
        scrollable: mainScroll);
    expect(find.text('Noticias y anuncios'), findsOneWidget);
    expect(find.text(data.news.first.title), findsOneWidget);
  });

  testWidgets('con el club entre los 3 primeros muestra los 4 primeros',
      (tester) async {
    final table = data.standings('primera');
    visitor(table.first.club.id);
    phone(tester);
    await pumpApp(tester);

    for (final r in table.take(4)) {
      expect(find.text(r.club.name), findsWidgets, reason: r.club.name);
    }
    expect(find.text(table[4].club.name), findsNothing);
    expect(find.text('Puntos · líder'), findsOneWidget);
  });

  testWidgets('si el club descansa, la tarjeta lo indica', (tester) async {
    final resting = data.round(data.nextRound)!.restingClubId;
    visitor(resting);
    phone(tester);
    await pumpApp(tester);

    expect(find.text('Libre en la fecha ${data.nextRound}'), findsOneWidget);
    expect(find.text('Ver fixture →'), findsOneWidget);
  });

  testWidgets('el suscriptor ve su serie y no la invitación a suscribirse',
      (tester) async {
    account('suscriptor');
    phone(tester);
    await pumpApp(tester);

    final player = data.player(testAccount('suscriptor')['jugador'] as String)!;
    final serie = data.serie(player.serieId)!;
    expect(find.text('TU EQUIPO · ${serie.name.toUpperCase()}'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Noticias y anuncios'), 200,
        scrollable: mainScroll);
    await tester.drag(find.byType(ListView).first, const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.text('Hazte suscriptor'), findsNothing);
  });

  testWidgets('el visitante sin club ve el aviso y la clasificación',
      (tester) async {
    visitor();
    phone(tester);
    await pumpApp(tester);

    expect(find.textContaining('Elige tu club desde Más'), findsOneWidget);
    expect(find.textContaining('TU EQUIPO'), findsNothing);
    expect(find.text('PRÓXIMO PARTIDO'), findsNothing);
    expect(find.text('Clasificación'), findsOneWidget);
    for (final r in data.standings('primera').take(4)) {
      expect(find.text(r.club.name), findsOneWidget, reason: r.club.name);
    }
  });

  testWidgets('el administrador no tiene "tu equipo"', (tester) async {
    account('admin');
    phone(tester);
    await pumpApp(tester);

    expect(find.textContaining('TU EQUIPO'), findsNothing);
    // Su Más no tiene "Mi club": no se le pide elegir uno.
    expect(find.textContaining('Elige tu club desde Más'), findsNothing);
    expect(find.text('Clasificación'), findsOneWidget);
  });

  testWidgets('el turno no ve "Hazte suscriptor"', (tester) async {
    phone(tester);
    account('turno');
    await pumpApp(tester);
    await tester.drag(find.byType(ListView).first, const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.text('Hazte suscriptor'), findsNothing);
  });

  testWidgets('el jugador sin suscripción ve "Hazte suscriptor"',
      (tester) async {
    phone(tester);
    account('jugador');
    await pumpApp(tester);
    await tester.drag(find.byType(ListView).first, const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.text('Hazte suscriptor'), findsOneWidget);
  });

  group('lógica de Inicio', () {
    final table = data.standings('primera');

    test('filas: el club en el 4.º lugar da los 4 primeros', () {
      final rows = inicioStandingRows(table, table[3].club.id);
      expect(rows, table.take(4).toList());
    });

    test('filas: más abajo, los 3 primeros y el propio club', () {
      final rows = inicioStandingRows(table, table[10].club.id);
      expect(rows, [...table.take(3), table[10]]);
    });

    test('filas: sin club, los 4 primeros', () {
      expect(inicioStandingRows(table, null), table.take(4).toList());
    });

    test('textos sin partido', () {
      final round = data.round(data.nextRound)!;
      expect(InicioPageTestHooks.noMatchText(null, 35, 'bo'),
          'No hay más fechas programadas.');
      expect(
          InicioPageTestHooks.noMatchText(
              round, round.number, round.restingClubId),
          'Libre en la fecha ${round.number}');
      final playing = data.clubs
          .firstWhere((c) => c.id != round.restingClubId)
          .id;
      expect(InicioPageTestHooks.noMatchText(round, round.number, playing),
          'Sin partido en la fecha ${round.number}');
    });

    test('la invitación a suscribirse depende de la suscripción, como Más',
        () {
      UserAccount of(Profile p) => data.users.firstWhere((u) => u.profile == p);
      final subscriber = of(Profile.subscriber);
      final player = of(Profile.player);
      final turno = of(Profile.turno);
      final admin = of(Profile.admin);
      bool invites(UserAccount? a, [Profile? viewAs]) =>
          InicioPage.invitesToSubscribe(
              Session(account: a, clubId: a?.clubId, viewAs: viewAs));

      expect(invites(null), isTrue, reason: 'visitante');
      expect(invites(player), isTrue, reason: 'jugador sin suscripción');
      expect(invites(subscriber), isFalse, reason: 'suscriptor');
      // Turno y administrador no la ven (como en Más), aunque el turno sea
      // un jugador sin suscripción.
      expect(turno.subscribed, isFalse);
      expect(invites(turno), isFalse, reason: 'turno');
      expect(invites(admin), isFalse, reason: 'administrador');
      // "Ver la app como": Suscriptor se ve suscrito (demostración); Turno
      // y Administrador no la ven.
      expect(invites(player, Profile.subscriber), isFalse);
      expect(invites(player, Profile.turno), isFalse);
      expect(invites(subscriber, Profile.admin), isFalse);
    });
  });

  testWidgets('los enlaces cambian de pestaña', (tester) async {
    visitor('bo');
    phone(tester);
    await pumpApp(tester);
    expect(selectedTab(tester), 0);

    await tester.tap(find.text('Ver fixture →'));
    await tester.pumpAndSettle();
    expect(selectedTab(tester), 1);

    await tester.tap(find.text('Inicio').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Ver tabla completa'));
    await tester.tap(find.text('Ver tabla completa'));
    await tester.pumpAndSettle();
    expect(selectedTab(tester), 2);
  });

  testWidgets('campana, "Ver todas" y noticias abren Noticias en Más',
      (tester) async {
    visitor('bo');
    phone(tester);
    await pumpApp(tester);

    Future<void> expectOpensNews(Finder target) async {
      // La lista es perezosa: se desplaza hasta que el destino exista.
      await tester.scrollUntilVisible(target, 200, scrollable: mainScroll);
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(find.byType(NoticiasPage), findsOneWidget);
      // Dentro de Más, con la barra a la vista (mockup "Noticias").
      expect(selectedTab(tester), 4);
      // "Volver" lleva al menú de Más; se vuelve a Inicio con la barra.
      await tester.tap(find.bySemanticsLabel('Volver'));
      await tester.pumpAndSettle();
      expect(find.byType(NoticiasPage), findsNothing);
      await tester.tap(find.text('Inicio').last);
      await tester.pumpAndSettle();
    }

    await expectOpensNews(find.byIcon(Icons.notifications_none_rounded));
    await expectOpensNews(find.text('Ver todas'));
    await expectOpensNews(find.descendant(
        of: find.byType(InicioPage), matching: find.text(data.news.first.title)));
  });

  testWidgets('"Hazte suscriptor" abre Suscripción dentro de Más', (
    tester,
  ) async {
    visitor('bo');
    phone(tester);
    await pumpApp(tester);

    final target = find.text('Hazte suscriptor');
    await tester.scrollUntilVisible(target, 200, scrollable: mainScroll);
    // Construido en el área de caché no basta: se trae a la vista.
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
    expect(find.byType(SuscripcionPage), findsOneWidget);
    // Con la barra a la vista y Más activa, como el mockup.
    final bar = tester.widget<AppBottomNav>(find.byType(AppBottomNav));
    expect(bar.items[bar.selectedIndex].label, 'Más');
  });

  for (final size in const [Size(320, 640), Size(1280, 800)]) {
    testWidgets('sin desbordes a ${size.width.toInt()} px', (tester) async {
      visitor('bo');
      phone(tester, size);
      await pumpApp(tester);
      expect(tester.takeException(), isNull);

      await tester.drag(find.byType(ListView).first, const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Hazte suscriptor'), findsOneWidget);
    });

    testWidgets('sin club y sin desbordes a ${size.width.toInt()} px',
        (tester) async {
      visitor();
      phone(tester, size);
      await pumpApp(tester);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('modo oscuro sin errores', (tester) async {
    SharedPreferences.setMockInitialValues({
      'session_kind': 'visitor',
      'session_club': 'bo',
      'appearance': 'dark',
    });
    phone(tester);
    await pumpApp(tester);

    final context = tester.element(find.text('Clasificación'));
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(ListView).first, const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  for (final scale in const [1.5, 2.0]) {
    for (final club in const ['bo', null]) {
      testWidgets(
          'letra $scale a 320 px ${club == null ? 'sin club' : 'con club'}: '
          'sin desbordes', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        visitor(club);
        phone(tester, const Size(320, 640));
        await pumpApp(tester);
        expect(tester.takeException(), isNull);

        if (club != null) {
          // "Ver fixture →" queda dentro de la tarjeta del próximo partido.
          final link = find.text('Ver fixture →');
          final screen = tester.getRect(find.byType(InicioPage));
          expect(tester.getRect(link).right, lessThanOrEqualTo(screen.right));
        }

        // Toda la pantalla, de arriba abajo.
        for (var i = 0; i < 8; i++) {
          await tester.drag(
              find.byType(ListView).first, const Offset(0, -300));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      });
    }
  }
}
