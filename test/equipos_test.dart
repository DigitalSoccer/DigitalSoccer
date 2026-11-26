import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/core/theme.dart';
import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/league_repository.dart';
import 'package:anfa_chiguayante/data/league_scope.dart';
import 'package:anfa_chiguayante/features/club/club_page.dart';
import 'package:anfa_chiguayante/features/equipos/equipos_page.dart';
import 'package:anfa_chiguayante/features/partidos/partidos_page.dart';
import 'package:anfa_chiguayante/features/tabla/tabla_page.dart';
import 'package:anfa_chiguayante/shared/app_bottom_nav.dart';
import 'package:anfa_chiguayante/shared/empty_notice.dart';
import 'package:anfa_chiguayante/shared/fitted_name.dart';
import 'package:anfa_chiguayante/shared/focus_outline.dart';
import 'package:anfa_chiguayante/shared/text_search.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Etapa 3: pantalla Equipos (buscador y grilla de clubes).
void main() {
  final data = LeagueData.fromJson(
    jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
        as Map<String, dynamic>,
  );

  /// Orden y nombres del mockup "Equipos".
  const mockupOrder = [
    'A. Prat', "Bdo. O'Higgins", 'Chiguayante Sur', 'El Tigre', 'El Valle',
    'Ferrobadminton', 'Independiente', 'Jackson', 'Leinenweber',
    'Maestranza', 'Magallanes', 'Nacional', 'San Pablo', 'Shaub F.C.',
    'U.L. Bolzhauser', 'U.L. Carrera', 'Unión Angamos',
  ];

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

  // Pantalla alta: todas las tarjetas quedan construidas.
  const tall = Size(390, 2000);

  final nav = find.byType(AppBottomNav);
  Finder tab(String label) =>
      find.descendant(of: nav, matching: find.text(label));

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(tab(label));
    await tester.pumpAndSettle();
  }

  Future<void> openEquipos(WidgetTester tester) async {
    await pumpApp(tester);
    await openTab(tester, 'Equipos');
  }

  final page = find.byType(EquiposPage);
  final search = find.byKey(const ValueKey('equipos-buscador'));
  final total = find.byKey(const ValueKey('equipos-total'));
  final cards = find.descendant(
    of: page,
    matching: find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('equipo-'),
    ),
  );
  Finder cardOf(String clubId) => find.descendant(
    of: page,
    matching: find.byKey(ValueKey('equipo-$clubId')),
  );
  final noResults = find.byKey(const ValueKey('equipos-sin-resultados'));

  /// Ids de las tarjetas en orden de lectura (por filas, de izquierda a
  /// derecha).
  List<String> shownIds(WidgetTester tester) {
    Offset topLeft(Element e) =>
        (e.renderObject! as RenderBox).localToGlobal(Offset.zero);
    final elements = cards.evaluate().toList()
      ..sort((a, b) {
        final pa = topLeft(a);
        final pb = topLeft(b);
        final dy = pa.dy.compareTo(pb.dy);
        return dy != 0 ? dy : pa.dx.compareTo(pb.dx);
      });
    return [
      for (final e in elements)
        (e.widget.key! as ValueKey<String>).value.substring('equipo-'.length),
    ];
  }

  String selectedTab(WidgetTester tester) {
    final bar = tester.widget<AppBottomNav>(nav);
    return bar.items[bar.selectedIndex].label;
  }

  bool searchFocused(WidgetTester tester) =>
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('equipos-buscador'), skipOffstage: false),
          )
          .focusNode!
          .hasFocus;

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(search, text);
    await tester.pumpAndSettle();
  }

  /// Fondo de las tarjetas de clubes.
  Iterable<Color?> cardColors(WidgetTester tester) => [
    for (final m in tester.widgetList<Material>(
      find.descendant(of: cards, matching: find.byType(Material)),
    ))
      m.color,
  ];

  group('búsqueda (sin la pantalla)', () {
    test('ignora mayúsculas, tildes y espacios repetidos', () {
      expect(foldForSearch('  Unión   ANGAMOS '), 'union angamos');
      expect(foldForSearch('Ñuble Pingüino'), 'nuble pinguino');
    });

    test('quita puntos, apóstrofos y comillas, rectos y tipográficos', () {
      const folded = 'bdo ohiggins';
      for (final text in [
        "Bdo. O'Higgins",
        'Bdo. O’Higgins', // comilla tipográfica de iOS (U+2019)
        'Bdo. O‘Higgins',
        'Bdo. O´Higgins',
        'Bdo. O`Higgins',
        'Bdo. OʼHiggins',
      ]) {
        expect(foldForSearch(text), folded, reason: text);
      }
      expect(foldForSearch('“Shaub F.C.”'), 'shaub fc');
      expect(foldForSearch('«U.L. Carrera»'), 'ul carrera');
      // Guiones, rayas y barras separan como un espacio.
      expect(foldForSearch('Unión-Angamos'), 'union angamos');
      expect(foldForSearch('Unión — Angamos'), 'union angamos');
      expect(foldForSearch('El Valle/El Tigre'), 'el valle el tigre');
    });

    test('compara sin espacios con la misma función en ambos lados', () {
      expect(matchesSearch("Bdo. O'Higgins", 'O’Higgins'), isTrue);
      expect(matchesSearch("Bdo. O'Higgins", 'ohiggins'), isTrue);
      expect(matchesSearch('Shaub F.C.', 'shaub-fc'), isTrue);
      expect(matchesSearch('Jackson', ''), isTrue);
      expect(matchesSearch('Jackson', 'nacional'), isFalse);
    });

    test('las búsquedas con puntuación y espacios encuentran su club', () {
      const expected = {
        'ohiggins': ['bo'],
        'o higgins': ['bo'],
        'O’Higgins': ['bo'],
        "o'higgins": ['bo'],
        'bdo o': ['bo'],
        'ul bolzhauser': ['ub'],
        'ul': ['ub', 'uc'],
        'shaub fc': ['sf'],
        'shaubfc': ['sf'],
        'unión-angamos': ['ua'],
      };
      for (final entry in expected.entries) {
        expect(
          [for (final c in EquiposPage.filter(data.clubs, entry.key)) c.id],
          entry.value,
          reason: entry.key,
        );
      }
      // Solo puntuación: como una búsqueda vacía.
      expect(EquiposPage.filter(data.clubs, ' .’- '), hasLength(17));
    });

    test('ordena como el mockup y filtra por nombre o nombre completo', () {
      expect([for (final c in EquiposPage.filter(data.clubs, '')) c.name],
          mockupOrder);
      expect([for (final c in EquiposPage.filter(data.clubs, 'bernardo')) c.id],
          ['bo']);
      expect(EquiposPage.filter(data.clubs, 'xyz'), isEmpty);
    });

    test('cuenta los clubes', () {
      expect(EquiposPage.countLabel(17), '17 clubes');
      expect(EquiposPage.countLabel(1), '1 club');
    });
  });

  testWidgets('como el mockup: "17 clubes", buscador y grilla de dos '
      'columnas en orden alfabético', (tester) async {
    visitor('bo');
    phone(tester, tall);
    await openEquipos(tester);

    expect(selectedTab(tester), 'Equipos');
    expect(
      find.descendant(of: page, matching: find.text('Equipos')),
      findsOneWidget,
    );
    expect(tester.widget<Text>(total).data, '${data.clubs.length} clubes');
    expect(
      find.descendant(of: search, matching: find.text('Buscar club')),
      findsOneWidget,
    );
    expect(cards, findsNWidgets(17));

    // Orden alfabético, por filas de dos.
    final byName = {for (final c in data.clubs) c.name: c.id};
    expect(shownIds(tester), [for (final n in mockupOrder) byName[n]]);

    // Cada tarjeta: escudo con las iniciales y el nombre.
    for (final club in data.clubs) {
      final texts = [
        for (final t in tester.widgetList<Text>(
          find.descendant(of: cardOf(club.id), matching: find.byType(Text)),
        ))
          t.data,
      ];
      expect(texts, [club.initials, club.name], reason: club.name);
    }

    // Dos columnas del mismo ancho; las de una fila, del mismo alto.
    final a = tester.getRect(cardOf('ap'));
    final b = tester.getRect(cardOf('bo'));
    final c = tester.getRect(cardOf('cs'));
    expect(a.top, b.top);
    expect(a.width, b.width);
    expect(a.height, b.height);
    expect(b.left - a.right, AppSpacing.gap);
    expect(c.left, a.left);
    expect(c.top - a.bottom, AppSpacing.gap);
    expect(a.height, greaterThanOrEqualTo(AppSizes.teamCardMinHeight));
    expect(a.left, AppSpacing.screen);
    expect(tester.getSize(search).height,
        greaterThanOrEqualTo(AppSizes.searchField));
    expect(tester.takeException(), isNull);
  });

  group('búsqueda', () {
    testWidgets('con y sin tildes, en mayúsculas o minúsculas', (tester) async {
      visitor('bo');
      phone(tester, tall);
      await openEquipos(tester);

      for (final query in ['unión', 'UNION', 'Union Angamos', 'angamos']) {
        await type(tester, query);
        expect(shownIds(tester), ['ua'], reason: query);
      }
      // Una tilde que el nombre no tiene también encuentra.
      await type(tester, 'ferrobádminton');
      expect(shownIds(tester), ['fb']);

      // Varias coincidencias, en orden.
      await type(tester, 'u.l.');
      expect(shownIds(tester), ['ub', 'uc']);
      await type(tester, 'el ');
      expect(shownIds(tester), ['et', 'ev']);

      // El total no cambia mientras se busca.
      expect(tester.widget<Text>(total).data, '17 clubes');
      expect(noResults, findsNothing);
    });

    testWidgets('sin resultados muestra el aviso y al borrar vuelven todos',
        (tester) async {
      visitor('bo');
      phone(tester, tall);
      await openEquipos(tester);

      await type(tester, 'Colo Colo');
      expect(cards, findsNothing);
      expect(noResults, findsOneWidget);
      expect(
        find.descendant(of: noResults, matching: find.text('Sin resultados')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: noResults,
          matching: find.text('Ningún club coincide con "Colo Colo".'),
        ),
        findsOneWidget,
      );
      expect(tester.widget<Text>(total).data, '17 clubes');

      await type(tester, '');
      expect(noResults, findsNothing);
      expect(cards, findsNWidgets(17));
      expect(tester.takeException(), isNull);
    });
  });

  group('abrir un club', () {
    testWidgets('se abre dentro de Equipos con la barra a la vista y '
        '"atrás" vuelve a la grilla con la búsqueda', (tester) async {
      visitor('bo');
      phone(tester);
      await openEquipos(tester);
      await type(tester, 'jack');

      await tester.tap(cardOf('ja'));
      await tester.pumpAndSettle();
      final soon = find.byType(ClubPage);
      expect(soon, findsOneWidget);
      expect(tester.widget<ClubPage>(soon).club.id, 'ja');

      // La barra sigue a la vista, bajo el club, con Equipos activa.
      expect(nav.hitTestable(), findsOneWidget);
      expect(selectedTab(tester), 'Equipos');
      expect(tester.getRect(soon).bottom,
          lessThanOrEqualTo(tester.getRect(nav).top));

      await tester.tap(find.bySemanticsLabel('Volver a equipos'));
      await tester.pumpAndSettle();
      expect(soon, findsNothing);
      expect(shownIds(tester), ['ja']);
    });

    testWidgets('con el lector de pantalla, el doble toque abre el club',
        (tester) async {
      final handle = tester.ensureSemantics();
      visitor('bo');
      phone(tester);
      await openEquipos(tester);
      await type(tester, 'jack');

      final club = data.club('ja')!;
      tester.semantics.tap(find.semantics.byPredicate(
          (n) => n.label == club.name && n.getSemanticsData().hasAction(
              SemanticsAction.tap)));
      await tester.pumpAndSettle();
      final detail = find.byType(ClubPage);
      expect(detail, findsOneWidget);
      expect(tester.widget<ClubPage>(detail).club.id, 'ja');
      handle.dispose();
    });

    testWidgets('el atrás del teléfono y la pestaña Equipos vuelven a la '
        'grilla', (tester) async {
      visitor('bo');
      phone(tester);
      await openEquipos(tester);

      await tester.tap(cardOf('ap'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(ClubPage), findsNothing);
      expect(page, findsOneWidget);

      await tester.tap(cardOf('ap'));
      await tester.pumpAndSettle();
      await openTab(tester, 'Equipos');
      expect(find.byType(ClubPage), findsNothing);
      expect(page, findsOneWidget);
    });

    testWidgets('otra pestaña deja el club abierto en Equipos',
        (tester) async {
      visitor('bo');
      phone(tester);
      await openEquipos(tester);

      await tester.tap(cardOf('ap'));
      await tester.pumpAndSettle();
      await openTab(tester, 'Inicio');
      expect(find.byType(ClubPage), findsNothing);

      await openTab(tester, 'Equipos');
      expect(find.byType(ClubPage), findsOneWidget);
    });

    testWidgets('desde la Tabla se abre en Equipos, sobre la grilla',
        (tester) async {
      visitor('bo');
      phone(tester);
      await pumpApp(tester);
      await openTab(tester, 'Tabla');

      final leader = data.standings('primera').first.club;
      await tester.tap(find.descendant(
        of: find.byType(TablaPage),
        matching: find.byKey(ValueKey('tabla-${leader.id}')),
      ));
      await tester.pumpAndSettle();
      expect(find.byType(ClubPage), findsOneWidget);
      expect(selectedTab(tester), 'Equipos');
      expect(nav.hitTestable(), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Volver a equipos'));
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);
      expect(cards, findsWidgets);
    });

    testWidgets('desde la Tabla, el atrás del teléfono vuelve a la grilla',
        (tester) async {
      visitor('bo');
      phone(tester);
      await pumpApp(tester);
      await openTab(tester, 'Tabla');

      final leader = data.standings('primera').first.club;
      await tester.tap(find.descendant(
        of: find.byType(TablaPage),
        matching: find.byKey(ValueKey('tabla-${leader.id}')),
      ));
      await tester.pumpAndSettle();
      expect(find.byType(ClubPage), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(ClubPage), findsNothing);
      expect(selectedTab(tester), 'Equipos');
      expect(page, findsOneWidget);
      expect(cards, findsWidgets);
    });
  });

  group('"Buscar equipo"', () {
    Future<void> tapSearchIn(WidgetTester tester, Type screen) async {
      await tester.tap(find.descendant(
        of: find.byType(screen),
        matching: find.bySemanticsLabel('Buscar equipo'),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('desde Partidos lleva a Equipos con el buscador enfocado',
        (tester) async {
      visitor('bo');
      phone(tester);
      await pumpApp(tester);
      await openTab(tester, 'Partidos');
      expect(searchFocused(tester), isFalse);

      await tapSearchIn(tester, PartidosPage);
      expect(selectedTab(tester), 'Equipos');
      expect(page, findsOneWidget);
      expect(searchFocused(tester), isTrue);
      expect(find.text('La búsqueda de equipos estará disponible pronto.'),
          findsNothing);

      // Se puede escribir de inmediato.
      await tester.enterText(search, 'nacional');
      await tester.pumpAndSettle();
      expect(shownIds(tester), ['na']);
    });

    testWidgets('desde Tabla lleva a Equipos con el buscador enfocado y '
        'cierra un club abierto', (tester) async {
      visitor('bo');
      phone(tester);
      await openEquipos(tester);
      await tester.tap(cardOf('ap'));
      await tester.pumpAndSettle();
      await openTab(tester, 'Tabla');

      await tapSearchIn(tester, TablaPage);
      expect(selectedTab(tester), 'Equipos');
      expect(find.byType(ClubPage), findsNothing);
      expect(page, findsOneWidget);
      expect(searchFocused(tester), isTrue);
    });

    testWidgets('conserva la búsqueda anterior', (tester) async {
      visitor('bo');
      phone(tester);
      await openEquipos(tester);
      await type(tester, 'jack');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await openTab(tester, 'Partidos');

      await tapSearchIn(tester, PartidosPage);
      expect(selectedTab(tester), 'Equipos');
      expect(searchFocused(tester), isTrue);
      expect(tester.widget<TextField>(search).controller!.text, 'jack');
      expect(shownIds(tester), ['ja']);
    });

    testWidgets('fuera de la navegación principal lo marca un assert',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => openTeamSearch(context),
              child: const Text('Buscar equipo'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Buscar equipo'));
      await tester.pump();
      expect(tester.takeException(), isA<AssertionError>());
    });
  });

  group('perfiles', () {
    // El mockup no destaca al club propio: todas las tarjetas iguales.
    final profiles = <String, void Function()>{
      'visitante sin club': () => visitor(),
      'visitante con club': () => visitor('bo'),
      'jugador': () => account('jugador'),
      'suscriptor': () => account('suscriptor'),
      'turno': () => account('turno'),
      'administrador': () => account('admin'),
    };
    for (final entry in profiles.entries) {
      testWidgets('${entry.key}: los 17 clubes, sin destacar ninguno',
          (tester) async {
        entry.value();
        phone(tester, tall);
        await openEquipos(tester);

        expect(cards, findsNWidgets(17));
        expect(cardColors(tester).toSet(), {AppColors.light.surface});
        expect(tester.takeException(), isNull);

        await tester.tap(cardOf('me'));
        await tester.pumpAndSettle();
        expect(find.byType(ClubPage), findsOneWidget);
        expect(selectedTab(tester), 'Equipos');
      });
    }
  });

  group('buscador', () {
    testWidgets('la lupa y el texto van donde los pone el mockup',
        (tester) async {
      visitor('bo');
      phone(tester);
      await openEquipos(tester);

      final field = tester.getRect(search);
      final text = tester.getRect(
        find.descendant(of: search, matching: find.byType(EditableText)),
      );
      final icon = tester.getRect(
        find.descendant(of: search, matching: find.byIcon(Icons.search_rounded)),
      );
      // `padding-left: 42px` dentro del borde de 1,5; lupa a 14 del borde.
      expect(text.left - field.left, closeTo(43.5, 0.01));
      expect(icon.left - field.left, 14);
      expect(icon.width, AppSizes.searchIcon);
      expect(field.height, AppSizes.searchField);
    });

    testWidgets('con el foco conserva el borde y suma el contorno de afuera',
        (tester) async {
      visitor('bo');
      phone(tester);
      await openEquipos(tester);

      final outline = find.descendant(
        of: page,
        matching: find.byWidgetPredicate(
          (w) => w is CustomPaint && w.foregroundPainter is FocusOutlinePainter,
        ),
      );
      expect(outline, findsNothing);

      await tester.tap(search);
      await tester.pumpAndSettle();
      expect(searchFocused(tester), isTrue);
      expect(outline, findsOneWidget);
      final painter = tester.widget<CustomPaint>(outline).foregroundPainter!
          as FocusOutlinePainter;
      expect(painter.color, AppColors.light.text);
      expect(painter.radius, AppRadius.md);

      final decoration = tester.widget<TextField>(search).decoration!;
      final border = decoration.focusedBorder! as OutlineInputBorder;
      expect(border.borderSide.color, AppColors.light.borderStrong);
      expect(border.borderSide.width, AppSizes.searchBorder);

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(outline, findsNothing);
    });
  });

  testWidgets('liga sin clubes: aviso y sin tarjetas', (tester) async {
    final json =
        jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
            as Map<String, dynamic>;
    final empty = LeagueData.fromJson({...json, 'clubes': <Object>[]});
    phone(tester);
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: LeagueScope(
        data: empty,
        repository: SampleLeagueRepository(DiskBundle()),
        child: const Scaffold(body: EquiposPage()),
      ),
    ));
    await tester.pumpAndSettle();

    final notice = find.byType(EmptyNotice);
    expect(notice, findsOneWidget);
    expect(
      find.descendant(of: notice, matching: find.text('Aún no hay clubes')),
      findsOneWidget,
    );
    expect(cards, findsNothing);
    expect(tester.widget<Text>(total).data, '0 clubes');
    expect(tester.takeException(), isNull);
  });

  testWidgets('modo oscuro: colores del tema y sin errores', (tester) async {
    visitor('bo', {'appearance': 'dark'});
    phone(tester, tall);
    await openEquipos(tester);

    expect(Theme.of(tester.element(page)).brightness, Brightness.dark);
    expect(cardColors(tester).toSet(), {AppColors.dark.surface});
    final field = tester.widget<TextField>(search);
    expect(field.decoration!.fillColor, AppColors.dark.background);

    await type(tester, 'zzz');
    expect(noResults, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('tamaños', () {
    for (final size in const [Size(320, 640), Size(1280, 800)]) {
      testWidgets('sin desbordes a ${size.width.toInt()} px', (tester) async {
        visitor('bo');
        phone(tester, size);
        await openEquipos(tester);
        expect(tester.takeException(), isNull);

        await tester.drag(page, const Offset(0, -3000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(cardOf('ua'), findsOneWidget);

        if (size.width > EquiposPage.maxContentWidth) {
          final first = tester.getRect(cards.first);
          expect(2 * first.width + AppSpacing.gap,
              lessThanOrEqualTo(EquiposPage.maxContentWidth));
          // Centrada.
          expect(first.left,
              (size.width - EquiposPage.maxContentWidth) / 2 +
                  AppSpacing.screen);
        }

        await type(tester, 'zzz');
        expect(noResults, findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    for (final width in const [320.0, 390.0]) {
      testWidgets('con letra grande (1,5) a ${width.toInt()} px no se '
          'desborda y los nombres no se cortan', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        visitor('bo');
        phone(tester, Size(width, 2400));
        await openEquipos(tester);
        expect(tester.takeException(), isNull);
        expect(cards, findsNWidgets(17));

        for (final club in data.clubs) {
          final paragraph = tester.renderObject<RenderParagraph>(
            find.descendant(
              of: cardOf(club.id),
              matching: find.text(club.name),
            ),
          );
          final style = (paragraph.text as TextSpan).style!;
          expect(style.fontSize,
              greaterThanOrEqualTo(AppText.teamNameSize * kMinNameScale));
          var fits = true;
          for (final word in club.name.split(' ')) {
            final painter = TextPainter(
              text: TextSpan(text: word, style: style),
              textDirection: TextDirection.ltr,
              textScaler: paragraph.textScaler,
            )..layout();
            if (painter.width > paragraph.constraints.maxWidth + 0.01) {
              fits = false;
            }
            painter.dispose();
          }
          // Cabe; si ni al 70 % cabe (letra de prueba), queda en el mínimo.
          expect(
            fits || style.fontSize == AppText.teamNameSize * kMinNameScale,
            isTrue,
            reason: club.name,
          );
        }
        expect(find.byType(EmptyNotice), findsNothing);
      });
    }
  });
}
