import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/core/theme.dart';
import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/league_repository.dart';
import 'package:anfa_chiguayante/data/league_scope.dart';
import 'package:anfa_chiguayante/features/inicio/inicio_page.dart';
import 'package:anfa_chiguayante/features/mas/mas_page.dart';
import 'package:anfa_chiguayante/features/noticias/noticias_page.dart';
import 'package:anfa_chiguayante/shared/app_bottom_nav.dart';
import 'package:anfa_chiguayante/shared/empty_notice.dart';
import 'package:anfa_chiguayante/shared/pill_chips.dart';
import 'package:anfa_chiguayante/shared/skeleton.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Etapa 3: pantalla Noticias y anuncios.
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

  // Pantalla alta: todas las tarjetas quedan a la vista.
  const tall = Size(390, 2400);

  final page = find.byType(NoticiasPage);

  String selectedTab(WidgetTester tester) {
    final nav = tester.widget<AppBottomNav>(find.byType(AppBottomNav));
    return nav.items[nav.selectedIndex].label;
  }

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(find.descendant(
        of: find.byType(AppBottomNav), matching: find.text(label)));
    await tester.pumpAndSettle();
  }

  /// Más → "Noticias y anuncios".
  Future<void> openFromMas(WidgetTester tester) async {
    await openTab(tester, 'Más');
    await tester.tap(find.descendant(
        of: find.byType(MasPage), matching: find.text('Noticias y anuncios')));
    await tester.pumpAndSettle();
  }

  Finder cardOf(String id) =>
      find.descendant(of: page, matching: find.byKey(ValueKey('noticia-$id')));

  // Todas las tarjetas de la pantalla.
  final cards = find.descendant(
    of: page,
    matching: find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('noticia-'),
    ),
  );

  /// Ids de las tarjetas en pantalla, de arriba abajo.
  List<String> shownIds(WidgetTester tester) {
    final list = [
      for (final e in cards.evaluate())
        (
          ((e.widget.key! as ValueKey<String>).value).substring(8),
          tester.getTopLeft(find.byWidget(e.widget)).dy,
        ),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    return [for (final c in list) c.$1];
  }

  String selectedChip(WidgetTester tester) => tester
      .widget<PillChips>(
          find.descendant(of: page, matching: find.byType(PillChips)))
      .selected;

  Future<void> pickChip(WidgetTester tester, String label,
      {bool settle = true}) async {
    final chip = find.descendant(
      of: find.descendant(of: page, matching: find.byType(PillChips)),
      matching: find.text(label),
    );
    // Los chips se desplazan a lo ancho: se trae el elegido a la vista.
    await tester.ensureVisible(chip);
    await tester.pump();
    await tester.tap(chip);
    settle ? await tester.pumpAndSettle() : await tester.pump();
  }

  /// Comprueba que cada tarjeta muestra lo suyo (etiqueta, título en el
  /// afiche y bajo él, y resumen) dentro de su propia tarjeta.
  void expectCards(WidgetTester tester, List<NewsItem> items) {
    expect(shownIds(tester), [for (final n in items) n.id]);
    for (final n in items) {
      final card = cardOf(n.id);
      expect(
        find.descendant(of: card, matching: find.text(NoticiasPage.tag(n.type))),
        findsOneWidget,
        reason: n.id,
      );
      // Título grande del afiche y título de la tarjeta.
      expect(find.descendant(of: card, matching: find.text(n.title)),
          findsNWidgets(2),
          reason: n.id);
      expect(find.descendant(of: card, matching: find.text(n.summary)),
          findsOneWidget,
          reason: n.id);
    }
  }

  // La pantalla sola, con un repositorio cuyas noticias controla la prueba.
  Future<void> pumpPage(WidgetTester tester, NewsRequest onNews,
      {Brightness brightness = Brightness.light}) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(brightness),
        home: LeagueScope(
          data: data,
          repository: _TestRepository(data, onNews),
          child: const NoticiasPage(),
        ),
      ),
    );
  }

  Future<List<NewsItem>> instant(NewsType? type) =>
      SynchronousFuture(data.newsOf(type));

  group('datos', () {
    test('las noticias van de la más nueva a la más antigua', () {
      final all = data.newsOf();
      expect(all, hasLength(data.news.length));
      for (var i = 1; i < all.length; i++) {
        expect(all[i].date.isAfter(all[i - 1].date), isFalse);
      }
      for (final type in NewsType.values) {
        expect(data.newsOf(type), [
          for (final n in all)
            if (n.type == type) n
        ]);
      }
    });

    test('con la misma fecha se respeta el orden del archivo', () {
      NewsItem item(String id, String date) => NewsItem(
            id: id,
            type: NewsType.news,
            title: id,
            summary: '',
            date: DateTime.parse(date),
            tone: 'azul',
          );
      final input = [
        item('a', '2026-10-01'),
        item('b', '2026-11-02'),
        item('c', '2026-11-05'),
        item('d', '2026-11-02'),
        item('e', '2026-11-02'),
      ];
      final sorted = LeagueData.newestFirst(input);
      expect([for (final n in sorted) n.id], ['c', 'b', 'd', 'e', 'a']);
      // Devuelve una copia: la lista recibida no cambia.
      expect([for (final n in input) n.id], ['a', 'b', 'c', 'd', 'e']);

      // Los datos quedan ordenados al crearse, aunque lleguen desordenados.
      final league = LeagueData(
        season: data.season,
        validatedRounds: data.validatedRounds,
        currentRound: data.currentRound,
        series: data.series,
        clubs: data.clubs,
        rounds: data.rounds,
        matches: data.matches,
        players: data.players,
        news: input,
        documents: data.documents,
        users: data.users,
      );
      expect([for (final n in league.news) n.id], ['c', 'b', 'd', 'e', 'a']);
      expect([for (final n in league.newsOf()) n.id], ['c', 'b', 'd', 'e', 'a']);
    });

    test('el repositorio de muestra filtra por tipo', () async {
      final repository = SampleLeagueRepository(DiskBundle());
      await repository.load();
      expect((await repository.news()).map((n) => n.id),
          data.newsOf().map((n) => n.id));
      expect((await repository.news(NewsType.event)).map((n) => n.id),
          data.newsOf(NewsType.event).map((n) => n.id));
    });
  });

  group('pantalla', () {
    testWidgets('como el mockup: cabecera, chips, tarjetas y pie',
        (tester) async {
      phone(tester, tall);
      await pumpPage(tester, instant);

      expect(find.descendant(of: page, matching: find.text('Noticias y anuncios')),
          findsOneWidget);
      expect(find.bySemanticsLabel('Volver'), findsOneWidget);
      final chips = tester.widget<PillChips>(
          find.descendant(of: page, matching: find.byType(PillChips)));
      expect(chips.options, ['Todo', 'Noticias', 'Anuncios', 'Eventos']);
      expect(selectedChip(tester), 'Todo');

      // Todas, de la más nueva a la más antigua.
      expectCards(tester, data.newsOf());
      expect(find.text(NoticiasPage.footer), findsOneWidget);
      // El pie va bajo la última tarjeta.
      expect(tester.getTopLeft(find.text(NoticiasPage.footer)).dy,
          greaterThan(tester.getBottomLeft(cardOf(data.newsOf().last.id)).dy));
      expect(find.byType(Skeleton), findsNothing);
    });

    testWidgets('afiche de 170 con el degradado del tono y la etiqueta',
        (tester) async {
      phone(tester, tall);
      await pumpPage(tester, instant);

      for (final n in data.newsOf()) {
        final poster = find.descendant(
          of: cardOf(n.id),
          matching: find.byWidgetPredicate((w) =>
              w is Container &&
              w.decoration is BoxDecoration &&
              (w.decoration! as BoxDecoration).gradient != null),
        );
        expect(poster, findsOneWidget, reason: n.id);
        expect(tester.getSize(poster).height, AppSizes.newsImage,
            reason: n.id);
        final gradient = (tester.widget<Container>(poster).decoration!
                as BoxDecoration)
            .gradient!;
        final (start, end, _) = AppNewsTones.of(n.tone);
        expect(gradient.colors, [start, end], reason: n.id);

        // Etiqueta arriba y título grande abajo, a 14 del borde.
        final box = tester.getRect(poster);
        final tagBox = tester.getRect(find
            .ancestor(
                of: find.descendant(
                    of: poster, matching: find.text(NoticiasPage.tag(n.type))),
                matching: find.byType(Container))
            .first);
        final big = tester.getRect(
            find.descendant(of: poster, matching: find.text(n.title)));
        expect(tagBox.top - box.top, AppSpacing.card, reason: n.id);
        expect(tagBox.left - box.left, AppSpacing.card, reason: n.id);
        expect(box.bottom - big.bottom, closeTo(AppSpacing.card, 0.01),
            reason: n.id);
        expect(big.width, lessThanOrEqualTo(AppSizes.newsPosterMaxWidth));

        // Etiqueta amarilla (invertida sobre el tono amarillo).
        final (tagBackground, tagText) =
            AppNewsTones.tag(tester.element(page), n.tone);
        final tag = tester.widget<Text>(find.descendant(
            of: cardOf(n.id), matching: find.text(NoticiasPage.tag(n.type))));
        expect(tag.style!.color, tagText, reason: n.id);
        expect(
          find.descendant(
            of: poster,
            matching: find.byWidgetPredicate((w) =>
                w is Container &&
                w.decoration is BoxDecoration &&
                (w.decoration! as BoxDecoration).color == tagBackground),
          ),
          findsOneWidget,
          reason: n.id,
        );
      }
      // En el mockup la etiqueta es amarilla con texto negro (los colores
      // de la marca del tema); sobre el tono amarillo, invertida.
      final context = tester.element(page);
      for (final tone in const ['azul', 'violeta', 'oscuro']) {
        expect(AppNewsTones.tag(context, tone),
            (AppColors.light.brand, AppColors.light.onBrand));
      }
      expect(AppNewsTones.tag(context, 'amarillo'),
          (AppColors.light.onBrand, AppColors.light.brand));
      // En claro, el borde de las tarjetas del mockup.
      for (final n in data.newsOf()) {
        final box = tester.widget<DecoratedBox>(find
            .descendant(of: cardOf(n.id), matching: find.byType(DecoratedBox))
            .first);
        expect((box.decoration as BoxDecoration).border,
            Border.all(color: AppColors.light.border, width: AppSizes.cardBorder));
      }
    });

    testWidgets('los chips filtran por tipo', (tester) async {
      phone(tester, tall);
      final asked = <NewsType?>[];
      await pumpPage(tester, (type) {
        asked.add(type);
        return instant(type);
      });

      for (final (label, type) in [
        ('Eventos', NewsType.event),
        ('Anuncios', NewsType.announcement),
        ('Noticias', NewsType.news),
        ('Todo', null),
      ]) {
        await pickChip(tester, label);
        expect(selectedChip(tester), label);
        final expected = data.newsOf(type);
        expect(expected, isNotEmpty, reason: label);
        expectCards(tester, expected);
        if (type != null) {
          for (final e in cards.evaluate()) {
            final id = (e.widget.key! as ValueKey<String>).value.substring(8);
            expect(data.news.firstWhere((n) => n.id == id).type, type);
          }
        }
      }
      // Cada chip se pide al repositorio (punto de carga real).
      expect(asked, [null, NewsType.event, NewsType.announcement,
          NewsType.news, null]);

      // Tocar el chip elegido no vuelve a pedir.
      await pickChip(tester, 'Todo');
      expect(asked, hasLength(5));
    });

    testWidgets('tocar una tarjeta no abre nada (el mockup no tiene detalle)',
        (tester) async {
      phone(tester, tall);
      await pumpPage(tester, instant);
      final first = data.newsOf().first;
      await tester.tap(find.descendant(
          of: cardOf(first.id), matching: find.text(first.summary)));
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);
      expect(find.descendant(of: cardOf(first.id), matching: find.byType(InkWell)),
          findsNothing);
    });
  });

  group('carga', () {
    testWidgets('esqueleto mientras llegan las noticias', (tester) async {
      phone(tester);
      final pending = Completer<List<NewsItem>>();
      await pumpPage(tester, (_) => pending.future);
      await tester.pump();

      expect(find.descendant(of: page, matching: find.byType(Skeleton)),
          findsOneWidget);
      expect(cards, findsNothing);
      expect(find.text(NoticiasPage.footer), findsNothing);
      // La cabecera y los chips ya se ven.
      expect(find.descendant(of: page, matching: find.byType(PillChips)),
          findsOneWidget);
      expect(tester.takeException(), isNull);

      pending.complete(data.newsOf());
      await tester.pumpAndSettle();
      expect(find.byType(Skeleton), findsNothing);
      expect(shownIds(tester).first, data.newsOf().first.id);
    });

    testWidgets('el esqueleto no se desborda a 320 px', (tester) async {
      phone(tester, const Size(320, 480));
      await pumpPage(tester, (_) => Completer<List<NewsItem>>().future);
      await tester.pump();
      expect(find.byType(Skeleton), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin publicaciones: aviso vacío general', (tester) async {
      phone(tester);
      await pumpPage(tester, (_) => SynchronousFuture(const <NewsItem>[]));

      final notice = find.descendant(of: page, matching: find.byType(EmptyNotice));
      expect(notice, findsOneWidget);
      expect(find.descendant(
              of: notice, matching: find.text(NoticiasPage.emptyTitle(null))),
          findsOneWidget);
      expect(cards, findsNothing);
      // El pie del mockup sigue a la vista.
      expect(find.text(NoticiasPage.footer), findsOneWidget);
    });

    testWidgets('chip sin publicaciones: aviso del chip', (tester) async {
      phone(tester);
      // Sin eventos en los datos.
      await pumpPage(
        tester,
        (type) => SynchronousFuture(type == NewsType.event
            ? const <NewsItem>[]
            : data.newsOf(type)),
      );
      expect(find.byType(EmptyNotice), findsNothing);

      await pickChip(tester, 'Eventos');
      final notice = find.descendant(of: page, matching: find.byType(EmptyNotice));
      expect(find.descendant(
              of: notice,
              matching: find.text(NoticiasPage.emptyTitle(NewsType.event))),
          findsOneWidget);
      expect(cards, findsNothing);

      await pickChip(tester, 'Anuncios');
      expect(find.byType(EmptyNotice), findsNothing);
      expectCards(tester, data.newsOf(NewsType.announcement));
    });

    testWidgets('error con "Reintentar"', (tester) async {
      phone(tester);
      var fail = true;
      var calls = 0;
      await pumpPage(tester, (type) {
        calls++;
        if (fail) return Future.error(Exception('sin conexión'));
        return instant(type);
      });
      await tester.pumpAndSettle();

      expect(find.text(NoticiasPage.loadError), findsOneWidget);
      expect(cards, findsNothing);
      expect(find.byType(Skeleton), findsNothing);

      fail = false;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(find.text(NoticiasPage.loadError), findsNothing);
      expect(shownIds(tester), [for (final n in data.newsOf()) n.id]);
    });

    testWidgets('un error al pedir también se avisa', (tester) async {
      phone(tester);
      await pumpPage(tester, (_) => throw StateError('sin repositorio'));
      await tester.pump();
      expect(find.text(NoticiasPage.loadError), findsOneWidget);
    });

    testWidgets('al cambiar de chip se descarta la respuesta vieja',
        (tester) async {
      phone(tester, tall);
      final pending = <(NewsType?, Completer<List<NewsItem>>)>[];
      await pumpPage(tester, (type) {
        final c = Completer<List<NewsItem>>();
        pending.add((type, c));
        return c.future;
      });
      await tester.pump();

      // "Todo" aún no llega y se elige "Eventos".
      await pickChip(tester, 'Eventos', settle: false);
      expect(pending.map((p) => p.$1), [null, NewsType.event]);
      expect(find.byType(Skeleton), findsOneWidget);

      // Llega "Eventos" y después la respuesta vieja de "Todo".
      pending[1].$2.complete(data.newsOf(NewsType.event));
      await tester.pump();
      pending[0].$2.complete(data.newsOf());
      await tester.pump();
      expect(selectedChip(tester), 'Eventos');
      expect(shownIds(tester),
          [for (final n in data.newsOf(NewsType.event)) n.id]);

      // Al revés: la vieja llega antes que la nueva, y tampoco se muestra.
      await pickChip(tester, 'Anuncios', settle: false);
      await pickChip(tester, 'Noticias', settle: false);
      pending[2].$2.complete(data.newsOf(NewsType.announcement));
      await tester.pump();
      expect(find.byType(Skeleton), findsOneWidget);
      expect(cards, findsNothing);
      pending[3].$2.complete(data.newsOf(NewsType.news));
      await tester.pump();
      expect(shownIds(tester),
          [for (final n in data.newsOf(NewsType.news)) n.id]);

      // Un error viejo tampoco pisa lo nuevo.
      await pickChip(tester, 'Todo', settle: false);
      await pickChip(tester, 'Eventos', settle: false);
      pending[5].$2.complete(data.newsOf(NewsType.event));
      await tester.pump();
      pending[4].$2.completeError(Exception('tarde'));
      await tester.pump();
      expect(find.text(NoticiasPage.loadError), findsNothing);
      expect(shownIds(tester),
          [for (final n in data.newsOf(NewsType.event)) n.id]);
    });
  });

  group('navegación', () {
    final profiles = <String, void Function()>{
      'visitante con club': () => visitor('bo'),
      'visitante sin club': visitor,
      'jugador': () => account('jugador'),
      'suscriptor': () => account('suscriptor'),
      'turno': () => account('turno'),
      'administrador': () => account('admin'),
    };

    for (final MapEntry(key: who, value: setUp) in profiles.entries) {
      testWidgets('$who: Más abre Noticias dentro de Más y "Volver" regresa',
          (tester) async {
        setUp();
        phone(tester, tall);
        await pumpApp(tester);
        await openFromMas(tester);

        expect(page, findsOneWidget);
        // Con la barra a la vista y Más activa (mockup).
        expect(find.byType(AppBottomNav), findsOneWidget);
        expect(selectedTab(tester), 'Más');
        // Lo mismo para todos los perfiles.
        expectCards(tester, data.newsOf());
        expect(tester.takeException(), isNull);

        await tester.tap(find.bySemanticsLabel('Volver'));
        await tester.pumpAndSettle();
        expect(page, findsNothing);
        expect(find.byType(MasPage), findsOneWidget);
      });
    }

    testWidgets('el atrás del teléfono y la pestaña Más vuelven al menú',
        (tester) async {
      account('suscriptor');
      phone(tester);
      await pumpApp(tester);

      await openFromMas(tester);
      expect(page, findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      expect(selectedTab(tester), 'Más');

      await openFromMas(tester);
      await openTab(tester, 'Más');
      expect(page, findsNothing);
      expect(find.byType(MasPage), findsOneWidget);

      // Cambiar de pestaña conserva la pantalla abierta.
      await openFromMas(tester);
      await openTab(tester, 'Tabla');
      await openTab(tester, 'Inicio');
      await tester.tap(find.descendant(
          of: find.byType(AppBottomNav), matching: find.text('Más')));
      await tester.pump();
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);
    });

    testWidgets('"Ver todas" de Inicio abre Noticias dentro de Más',
        (tester) async {
      visitor('bo');
      phone(tester);
      await pumpApp(tester);
      expect(selectedTab(tester), 'Inicio');

      final link = find.descendant(
          of: find.byType(InicioPage), matching: find.text('Ver todas'));
      await tester.scrollUntilVisible(link, 200,
          scrollable: find.byType(Scrollable).first);
      await tester.tap(link);
      await tester.pumpAndSettle();

      expect(page, findsOneWidget);
      expect(selectedTab(tester), 'Más');
      expect(selectedChip(tester), 'Todo');

      // "Volver" lleva al menú de Más (el mockup enlaza a Más).
      await tester.tap(find.bySemanticsLabel('Volver'));
      await tester.pumpAndSettle();
      expect(find.byType(MasPage), findsOneWidget);
      expect(selectedTab(tester), 'Más');
    });

    testWidgets(
        'abierta desde Inicio, el atrás del teléfono y la pestaña Más '
        'vuelven al menú de Más', (tester) async {
      visitor('bo');
      phone(tester);
      await pumpApp(tester);

      Future<void> openFromInicio() async {
        await openTab(tester, 'Inicio');
        await tester.tap(find.byIcon(Icons.notifications_none_rounded));
        await tester.pumpAndSettle();
        expect(page, findsOneWidget);
        expect(selectedTab(tester), 'Más');
      }

      // Atrás del teléfono.
      await openFromInicio();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      expect(find.byType(MasPage), findsOneWidget);
      expect(selectedTab(tester), 'Más');

      // Tocar Más en la barra.
      await openFromInicio();
      await openTab(tester, 'Más');
      expect(page, findsNothing);
      expect(find.byType(MasPage), findsOneWidget);
      expect(selectedTab(tester), 'Más');
    });

    testWidgets('desde Inicio cierra lo abierto antes en Más', (tester) async {
      account('suscriptor');
      phone(tester);
      await pumpApp(tester);

      // Perfil de jugador abierto en Más.
      await openTab(tester, 'Más');
      await tester.tap(find.text('Mi perfil de jugador'));
      await tester.pumpAndSettle();
      await openTab(tester, 'Inicio');

      await tester.tap(find.byIcon(Icons.notifications_none_rounded));
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Volver'));
      await tester.pumpAndSettle();
      // Vuelve al menú, no al perfil.
      expect(find.byType(MasPage), findsOneWidget);
      expect(find.text('Mi perfil de jugador'), findsOneWidget);
    });
  });

  group('tamaños y apariencia', () {
    for (final size in const [Size(320, 640), Size(1280, 800)]) {
      testWidgets('sin desbordes a ${size.width.toInt()} px', (tester) async {
        visitor('bo');
        phone(tester, size);
        await pumpApp(tester);
        await openFromMas(tester);
        expect(tester.takeException(), isNull);

        // El contenido no pasa del ancho máximo ni del de la pantalla.
        final first = cardOf(data.newsOf().first.id);
        final width = tester.getSize(first).width;
        expect(width,
            lessThanOrEqualTo(NoticiasPage.maxContentWidth - 2 * AppSpacing.screen));
        expect(tester.getRect(first).right, lessThanOrEqualTo(size.width));

        for (final chip in const ['Eventos', 'Todo']) {
          await tester.ensureVisible(find.descendant(
              of: find.byType(PillChips), matching: find.text(chip)));
          await tester.pumpAndSettle();
          await pickChip(tester, chip);
          expect(tester.takeException(), isNull);
        }
        for (var i = 0; i < 6; i++) {
          await tester.drag(
              find.descendant(of: page, matching: find.byType(ListView)),
              const Offset(0, -400));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        expect(find.text(NoticiasPage.footer), findsOneWidget);
      });
    }

    testWidgets('a 1280 px el contenido se centra', (tester) async {
      phone(tester, const Size(1280, 2400));
      await pumpPage(tester, instant);
      final card = tester.getRect(cardOf(data.newsOf().first.id));
      expect(card.width,
          NoticiasPage.maxContentWidth - 2 * AppSpacing.screen);
      expect(card.center.dx, closeTo(640, 0.5));
    });

    for (final width in const [320.0, 390.0]) {
      testWidgets('letra 1,5 a ${width.toInt()} px: el afiche crece',
          (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        phone(tester, Size(width, 3200));
        await pumpPage(tester, instant);
        expect(tester.takeException(), isNull);

        for (final n in data.newsOf()) {
          final card = cardOf(n.id);
          final tag = find.descendant(
              of: card, matching: find.text(NoticiasPage.tag(n.type)));
          final poster = find
              .descendant(of: card, matching: find.text(n.title))
              .first;
          // La etiqueta queda sobre el título grande, sin tocarse, y
          // ambos dentro de la tarjeta.
          expect(tester.getBottomLeft(tag).dy,
              lessThan(tester.getTopLeft(poster).dy));
          expect(tester.getRect(poster).right,
              lessThanOrEqualTo(tester.getRect(card).right));
        }
        // Con la letra grande el afiche crece en vez de desbordarse.
        final posters = find.descendant(
          of: page,
          matching: find.byWidgetPredicate((w) =>
              w is Container &&
              w.decoration is BoxDecoration &&
              (w.decoration! as BoxDecoration).gradient != null),
        );
        final heights = [
          for (final e in posters.evaluate())
            tester.getSize(find.byWidget(e.widget)).height,
        ];
        expect(heights, everyElement(greaterThanOrEqualTo(AppSizes.newsImage)));
        expect(heights, anyElement(greaterThan(AppSizes.newsImage)));

        for (final chip in const ['Noticias', 'Eventos']) {
          await pickChip(tester, chip);
          expect(tester.takeException(), isNull);
        }
      });
    }

    testWidgets('letra 1,5 en la app a 320 px: sin desbordes', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      visitor('bo');
      phone(tester, const Size(320, 640));
      await pumpApp(tester);
      await openFromMas(tester);
      expect(page, findsOneWidget);
      expect(tester.takeException(), isNull);
      for (var i = 0; i < 10; i++) {
        await tester.drag(
            find.descendant(of: page, matching: find.byType(ListView)),
            const Offset(0, -400));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('modo oscuro', (tester) async {
      SharedPreferences.setMockInitialValues({
        'session_kind': 'visitor',
        'session_club': 'bo',
        'appearance': 'dark',
      });
      phone(tester, tall);
      await pumpApp(tester);
      await openFromMas(tester);

      final context = tester.element(page);
      expect(Theme.of(context).brightness, Brightness.dark);
      expect(tester.takeException(), isNull);

      // Tarjetas sobre la superficie oscura, con el borde claro que las
      // separa del fondo (también las de afiche de tono oscuro).
      final first = cardOf(data.newsOf().first.id);
      for (final n in data.newsOf()) {
        final box = tester.widget<DecoratedBox>(find
            .descendant(of: cardOf(n.id), matching: find.byType(DecoratedBox))
            .first);
        final decoration = box.decoration as BoxDecoration;
        expect(decoration.color, AppColors.dark.surface, reason: n.id);
        expect(
            decoration.border,
            Border.all(
                color: AppColors.dark.newsCardBorder,
                width: AppSizes.cardBorder),
            reason: n.id);
      }
      expect(data.newsOf().where((n) => n.tone == 'oscuro'), isNotEmpty);
      // Mismas medidas que en claro: el borde no mueve el afiche.
      expect(
          tester.getSize(find.descendant(
              of: first,
              matching: find.byWidgetPredicate((w) =>
                  w is Container &&
                  w.decoration is BoxDecoration &&
                  (w.decoration! as BoxDecoration).gradient != null))),
          Size(tester.getSize(first).width - 2 * AppSizes.cardBorder,
              AppSizes.newsImage));
      // El afiche y su etiqueta son iguales en claro y en oscuro.
      final n = data.newsOf().first;
      final tag = tester.widget<Text>(find.descendant(
          of: first, matching: find.text(NoticiasPage.tag(n.type))));
      expect(tag.style!.color, AppNewsTones.tag(context, n.tone).$2);
      // El resumen, en el texto apagado del tema oscuro.
      final summary = tester.widget<Text>(
          find.descendant(of: first, matching: find.text(n.summary)));
      expect(summary.style!.color, AppColors.dark.textMuted);

      // Esqueleto, aviso vacío y error en oscuro.
      await pumpPage(tester, (_) => Completer<List<NewsItem>>().future,
          brightness: Brightness.dark);
      await tester.pump();
      expect(find.byType(Skeleton), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Una pantalla nueva (la anterior conserva su estado).
      await tester.pumpWidget(const SizedBox());
      await pumpPage(tester, (_) => SynchronousFuture(const <NewsItem>[]),
          brightness: Brightness.dark);
      await tester.pumpAndSettle();
      final notice = find.descendant(of: page, matching: find.byType(EmptyNotice));
      expect(notice, findsOneWidget);
      expect(Theme.of(tester.element(notice)).brightness, Brightness.dark);
      final title = tester.widget<Text>(find.descendant(
          of: notice, matching: find.text(NoticiasPage.emptyTitle(null))));
      expect(title.style!.color, AppColors.dark.text);
      expect(find.text(NoticiasPage.footer), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await pumpPage(tester, (_) => Future.error(Exception('sin conexión')),
          brightness: Brightness.dark);
      await tester.pumpAndSettle();
      expect(find.text(NoticiasPage.loadError), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

typedef NewsRequest = Future<List<NewsItem>> Function(NewsType? type);

/// Repositorio de prueba: las noticias las responde la prueba.
class _TestRepository with NoScoresheets implements LeagueRepository {
  final LeagueData data;
  final NewsRequest onNews;

  _TestRepository(this.data, this.onNews);

  @override
  Future<LeagueData> load() => SynchronousFuture(data);

  @override
  Future<List<Match>> fixture(int round, String serieId) =>
      SynchronousFuture(data.fixture(round, serieId));

  @override
  Future<List<StandingRow>> standings(String serieId) =>
      SynchronousFuture(data.standings(serieId));

  @override
  Future<List<NewsItem>> news([NewsType? type]) => onNews(type);
}
