import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/core/theme.dart';
import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/league_repository.dart';
import 'package:anfa_chiguayante/data/league_scope.dart';
import 'package:anfa_chiguayante/features/mas/mas_page.dart';
import 'package:anfa_chiguayante/features/reglamento/reglamento_page.dart';
import 'package:anfa_chiguayante/shared/app_bottom_nav.dart';
import 'package:anfa_chiguayante/shared/date_format.dart';
import 'package:anfa_chiguayante/shared/empty_notice.dart';
import 'package:anfa_chiguayante/shared/external_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Etapa 3: pantalla Reglamento.
void main() {
  // Los valores esperados se calculan con los mismos datos de muestra.
  final data = LeagueData.fromJson(
    jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  final docs = data.documents;
  final withFile = docs.firstWhere((d) => d.hasFile);
  final withoutFile = docs.firstWhere((d) => !d.hasFile);

  // Con la letra real (no la de prueba, de glifos cuadrados), para medir las
  // filas como en el teléfono.
  setUpAll(() async {
    final loader = FontLoader(AppFonts.family);
    for (final w in ['Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
      final bytes =
          File('assets/fonts/montserrat/Montserrat-$w.ttf').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  });

  /// Copia de los datos con otros documentos.
  LeagueData withDocuments(List<RuleDocument> documents) => LeagueData(
        season: data.season,
        validatedRounds: data.validatedRounds,
        currentRound: data.currentRound,
        series: data.series,
        clubs: data.clubs,
        rounds: data.rounds,
        matches: data.matches,
        players: data.players,
        news: data.news,
        documents: documents,
        users: data.users,
        benefits: data.benefits,
      );

  void visitor([String? clubId]) => SharedPreferences.setMockInitialValues({
        'session_kind': 'visitor',
        'session_club': ?clubId,
      });

  void account(String profile) => SharedPreferences.setMockInitialValues({
        'session_kind': 'account',
        'session_rut': testAccount(profile)['rut'] as String,
      });

  // Pantalla alta: todos los documentos quedan a la vista.
  const tall = Size(390, 2000);

  final page = find.byType(ReglamentoPage);
  final search = find.descendant(
      of: page, matching: find.byKey(const ValueKey('reglamento-buscador')));
  final hero = find.descendant(
      of: page, matching: find.byKey(const ValueKey('reglamento-portada')));
  final noResults = find.descendant(
      of: page,
      matching: find.byKey(const ValueKey('reglamento-sin-resultados')));

  Finder rowOf(String id) => find.descendant(
      of: page, matching: find.byKey(ValueKey('documento-$id')));

  // Todas las filas de documentos de la pantalla.
  final rows = find.descendant(
    of: page,
    matching: find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('documento-'),
    ),
  );

  /// Ids de las filas en pantalla, de arriba abajo.
  List<String> shownIds(WidgetTester tester) {
    final list = [
      for (final e in rows.evaluate())
        (
          (e.widget.key! as ValueKey<String>).value.substring(10),
          tester.getTopLeft(find.byWidget(e.widget)).dy,
        ),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    return [for (final r in list) r.$1];
  }

  String selectedTab(WidgetTester tester) {
    final nav = tester.widget<AppBottomNav>(find.byType(AppBottomNav));
    return nav.items[nav.selectedIndex].label;
  }

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(find.descendant(
        of: find.byType(AppBottomNav), matching: find.text(label)));
    await tester.pumpAndSettle();
  }

  /// Más → "Reglamento".
  Future<void> openFromMas(WidgetTester tester) async {
    await openTab(tester, 'Más');
    final item = find.descendant(
        of: find.byType(MasPage), matching: find.text('Reglamento'));
    await tester.ensureVisible(item);
    await tester.pumpAndSettle();
    await tester.tap(item);
    await tester.pumpAndSettle();
  }

  // La pantalla sola.
  Future<void> pumpPage(WidgetTester tester,
      {LeagueData? league, Brightness brightness = Brightness.light}) async {
    final d = league ?? data;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(brightness),
        home: LeagueScope(
          data: d,
          repository: SampleLeagueRepository(DiskBundle()),
          child: const ReglamentoPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(search, text);
    await tester.pumpAndSettle();
  }

  /// Comprueba que cada fila muestra su nombre y su fecha dentro de ella.
  void expectRows(WidgetTester tester, List<RuleDocument> expected) {
    expect(shownIds(tester), [for (final d in expected) d.id]);
    for (final d in expected) {
      final row = rowOf(d.id);
      expect(find.descendant(of: row, matching: find.text(d.title)),
          findsOneWidget,
          reason: d.id);
      expect(
          find.descendant(
              of: row, matching: find.text(ReglamentoPage.updatedLabel(d))),
          findsOneWidget,
          reason: d.id);
      expect(
          find.descendant(
              of: row, matching: find.byIcon(Icons.download_outlined)),
          findsOneWidget,
          reason: d.id);
    }
  }

  group('datos', () {
    test('12 documentos; casi todos con archivo de ejemplo', () {
      expect(docs, hasLength(12));
      expect(docs.where((d) => !d.hasFile).map((d) => d.id),
          unorderedEquals(['d10', 'd12']));
      for (final d in docs.where((d) => d.hasFile)) {
        // Nunca un archivo real: el dominio reservado de ejemplo.
        expect(Uri.parse(d.url!).host, 'example.com', reason: d.id);
      }
    });

    test('fecha "15 mar 2019", con "sep" (sin cambiar la fecha corta)', () {
      expect(dayMonthYear(DateTime(2019, 3, 15)), '15 mar 2019');
      expect(dayMonthYear(DateTime(2019, 9, 12)), '12 sep 2019');
      expect(dayMonthYear(DateTime(2020, 12, 2)), '2 dic 2020');
      expect(shortDate(DateTime(2026, 9, 12)), 'Sáb 12 sept');
      expect(ReglamentoPage.updatedLabel(docs.first),
          'Actualizado el 15 mar 2019');
    });

    test('el filtro busca en el título, en el orden del archivo', () {
      List<String> ids(String q) =>
          [for (final d in ReglamentoPage.filter(docs, q)) d.id];
      expect(ids(''), [for (final d in docs) d.id]);
      expect(ids('   '), [for (final d in docs) d.id]);
      expect(ids('infantil'), ['d1', 'd2']);
      expect(ids('PRIMERA'), ['d2', 'd5']);
      expect(ids('senior'), ['d7', 'd8']);
      expect(ids('s senior'), ['d8']);
      expect(ids('h ortiz'), ['d9']);
      // Con tilde en la búsqueda.
      expect(ids('Juvéniles'), ['d3']);
      expect(ids('árbitraje'), ['d12']);
      expect(ids('tarjeta roja'), isEmpty);

      // Con tilde en el título.
      final accented = [
        RuleDocument(
            id: 'x1', title: 'Árbitros y Categoría', updated: DateTime(2020)),
        RuleDocument(id: 'x2', title: 'Inscripción', updated: DateTime(2020)),
      ];
      List<String> idsIn(String q) =>
          [for (final d in ReglamentoPage.filter(accented, q)) d.id];
      expect(idsIn('arbitros'), ['x1']);
      expect(idsIn('CATEGORIA'), ['x1']);
      expect(idsIn('inscripcion'), ['x2']);
    });

    test('una URL vacía o con solo espacios cuenta como sin archivo', () {
      RuleDocument doc(String? url) =>
          RuleDocument(id: 'x', title: 'X', updated: DateTime(2020), url: url);
      expect(doc(null).hasFile, isFalse);
      expect(doc('').hasFile, isFalse);
      expect(doc('   ').hasFile, isFalse);
      expect(doc('https://example.com/x.pdf').hasFile, isTrue);
      expect(
          RuleDocument.fromJson(const {
            'id': 'x',
            'titulo': 'X',
            'actualizado': '2020-01-01',
            'url': '  ',
          }).url,
          isNull);
    });
  });

  group('pantalla', () {
    testWidgets('como el mockup: cabecera, buscador, tarjeta negra y lista',
        (tester) async {
      phone(tester, tall);
      await pumpPage(tester);

      expect(find.descendant(of: page, matching: find.text('Reglamento')),
          findsOneWidget);
      expect(find.bySemanticsLabel('Volver'), findsOneWidget);
      expect(search, findsOneWidget);
      expect(
          find.descendant(
              of: search, matching: find.text(ReglamentoPage.searchHint)),
          findsOneWidget);
      expect(tester.getSize(search).height, AppSizes.searchField);

      expect(find.descendant(
              of: hero, matching: find.text(ReglamentoPage.heroTitle)),
          findsOneWidget);
      expect(find.descendant(
              of: hero, matching: find.text(ReglamentoPage.heroBody)),
          findsOneWidget);

      // Los 12, en el orden del archivo, cada uno con su nombre, su fecha y
      // la flecha de descarga.
      expectRows(tester, docs);
      // Las fechas del mockup.
      expect(
          find.descendant(
              of: rowOf('d1'), matching: find.text('Actualizado el 15 mar 2019')),
          findsOneWidget);
      expect(
          find.descendant(
              of: rowOf('d3'), matching: find.text('Actualizado el 12 sep 2019')),
          findsOneWidget);

      // Medidas del mockup: filas de 68 con 10 de separación, la lista a 16
      // de la tarjeta negra y del borde.
      final first = tester.getRect(rowOf(docs[0].id));
      final second = tester.getRect(rowOf(docs[1].id));
      expect(first.height, AppSizes.documentRow);
      expect(second.top - first.bottom, AppSpacing.documentGap);
      expect(first.top - tester.getRect(hero).bottom, AppSpacing.lg);
      expect(first.left, AppSpacing.screen);
      expect(first.right, tall.width - AppSpacing.screen);
      // Tarjeta negra de 358 a 390 px, sin borde en claro (mockup).
      expect(tester.getSize(hero).width, 358);
      expect(
          (tester.widget<Container>(hero).decoration! as BoxDecoration).border,
          const Border());
      // El buscador alineado con el título (20 de cada lado).
      expect(tester.getRect(search).left, AppSpacing.xl);
      expect(tester.getRect(search).right, tall.width - AppSpacing.xl);
      expect(tester.takeException(), isNull);
    });

    testWidgets('el lector de pantalla anuncia si se puede descargar',
        (tester) async {
      final handle = tester.ensureSemantics();
      phone(tester, tall);
      await pumpPage(tester);
      expect(
          find.bySemanticsLabel(
              '${withFile.title}. ${ReglamentoPage.updatedLabel(withFile)}. '
              'Descargar'),
          findsOneWidget);
      expect(
          find.bySemanticsLabel(
              '${withoutFile.title}. '
              '${ReglamentoPage.updatedLabel(withoutFile)}. '
              'Aún no disponible'),
          findsOneWidget);
      handle.dispose();
    });

    testWidgets('sin documentos: aviso vacío bajo la tarjeta negra',
        (tester) async {
      phone(tester);
      await pumpPage(tester, league: withDocuments(const []));
      expect(hero, findsOneWidget);
      expect(rows, findsNothing);
      final notice = find.descendant(
          of: page, matching: find.byKey(const ValueKey('reglamento-vacio')));
      expect(
          find.descendant(
              of: notice, matching: find.text(ReglamentoPage.emptyTitle)),
          findsOneWidget);
      expect(
          find.descendant(
              of: notice, matching: find.text(ReglamentoPage.emptyBody)),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('búsqueda', () {
    testWidgets('filtra mientras se escribe, sin distinguir tildes',
        (tester) async {
      phone(tester, tall);
      await pumpPage(tester);

      await type(tester, 'infantil');
      expectRows(tester, [docs[0], docs[1]]);
      // La tarjeta negra sigue arriba.
      expect(hero, findsOneWidget);

      // Con tilde y mayúsculas en la búsqueda.
      await type(tester, 'JUVÉNILES');
      expectRows(tester, [docs.firstWhere((d) => d.id == 'd3')]);

      // Sin la puntuación del título.
      await type(tester, 's senior');
      expectRows(tester, [docs.firstWhere((d) => d.id == 'd8')]);

      // Al borrar vuelven todos.
      await type(tester, '');
      expectRows(tester, docs);
      expect(noResults, findsNothing);
    });

    testWidgets('con tilde en el título, se encuentra sin tilde',
        (tester) async {
      phone(tester, tall);
      final accented = [
        RuleDocument(
            id: 'x1', title: 'Categoría Mínima', updated: DateTime(2020, 9, 1)),
        RuleDocument(id: 'x2', title: 'Juveniles', updated: DateTime(2020)),
      ];
      await pumpPage(tester, league: withDocuments(accented));
      await type(tester, 'categoria minima');
      expectRows(tester, [accented.first]);
      expect(
          find.descendant(
              of: rowOf('x1'), matching: find.text('Actualizado el 1 sep 2020')),
          findsOneWidget);
    });

    testWidgets('sin resultados: aviso con lo buscado', (tester) async {
      phone(tester, tall);
      await pumpPage(tester);
      await type(tester, 'tarjeta roja ');

      expect(rows, findsNothing);
      expect(noResults, findsOneWidget);
      expect(
          find.descendant(
              of: noResults, matching: find.text(ReglamentoPage.noResultsTitle)),
          findsOneWidget);
      expect(
          find.descendant(
              of: noResults,
              matching: find.text('Ningún documento coincide con "tarjeta roja".')),
          findsOneWidget);
      expect(hero, findsOneWidget);
      expect(tester.takeException(), isNull);

      await type(tester, 'campeonato');
      expect(noResults, findsNothing);
      expectRows(tester, [docs.firstWhere((d) => d.id == 'd11')]);
    });
  });

  group('descarga', () {
    final launched = <Uri>[];
    var launchResult = true;
    var launchError = false;
    // Se corta en el único lanzador de la app (`ExternalLinks`).
    final original = ExternalLinks.launcher;
    setUp(() {
      launched.clear();
      launchResult = true;
      launchError = false;
      // Nunca se abre nada real en las pruebas.
      ExternalLinks.launcher = (url) async {
        launched.add(url);
        if (launchError) throw Exception('sin navegador');
        return launchResult;
      };
    });
    tearDown(() => ExternalLinks.launcher = original);

    Future<void> tapRow(WidgetTester tester, RuleDocument d) async {
      await tester.ensureVisible(rowOf(d.id));
      await tester.pumpAndSettle();
      await tester.tap(rowOf(d.id));
      await tester.pumpAndSettle();
    }

    testWidgets('con archivo: abre su URL, sin aviso', (tester) async {
      phone(tester, tall);
      await pumpPage(tester);
      for (final d in docs.where((d) => d.hasFile)) {
        launched.clear();
        await tapRow(tester, d);
        expect(launched, [Uri.parse(d.url!)], reason: d.id);
      }
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('si no se puede abrir, avisa', (tester) async {
      phone(tester, tall);
      await pumpPage(tester);

      launchResult = false;
      await tapRow(tester, withFile);
      expect(launched, [Uri.parse(withFile.url!)]);
      expect(find.text(ReglamentoPage.openError), findsOneWidget);

      // También si falla con un error.
      ScaffoldMessenger.of(tester.element(page)).removeCurrentSnackBar();
      await tester.pumpAndSettle();
      launchResult = true;
      launchError = true;
      await tapRow(tester, withFile);
      expect(launched, hasLength(2));
      expect(find.text(ReglamentoPage.openError), findsOneWidget);
    });

    testWidgets('sin archivo: aviso neutro y no abre nada', (tester) async {
      phone(tester, tall);
      await pumpPage(tester);
      for (final d in docs.where((d) => !d.hasFile)) {
        await tapRow(tester, d);
        expect(find.text(ReglamentoPage.unavailable), findsOneWidget,
            reason: d.id);
        expect(find.text(ReglamentoPage.openError), findsNothing);
      }
      expect(launched, isEmpty);
    });

    testWidgets('con el lector de pantalla: el doble toque abre o avisa',
        (tester) async {
      final handle = tester.ensureSemantics();
      phone(tester, tall);
      await pumpPage(tester);

      tester.semantics.tap(find.semantics.byLabel(
          '${withFile.title}. ${ReglamentoPage.updatedLabel(withFile)}. '
          'Descargar'));
      await tester.pumpAndSettle();
      expect(launched, [Uri.parse(withFile.url!)]);

      tester.semantics.tap(find.semantics.byLabel(
          '${withoutFile.title}. '
          '${ReglamentoPage.updatedLabel(withoutFile)}. '
          'Aún no disponible'));
      await tester.pumpAndSettle();
      expect(find.text(ReglamentoPage.unavailable), findsOneWidget);
      expect(launched, hasLength(1));
      handle.dispose();
    });

    testWidgets('si se sale antes de que termine, no avisa ni falla',
        (tester) async {
      final pending = Completer<bool>();
      ExternalLinks.launcher = (url) {
        launched.add(url);
        return pending.future;
      };
      visitor('bo');
      phone(tester, tall);
      await pumpApp(tester);
      await openFromMas(tester);
      await tester.tap(rowOf(withFile.id));
      await tester.pump();
      expect(launched, [Uri.parse(withFile.url!)]);

      // Atrás del teléfono antes de que el lanzador responda.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      pending.complete(false);
      await tester.pumpAndSettle();
      expect(find.text(ReglamentoPage.openError), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('en la app el aviso se ve sobre la barra', (tester) async {
      visitor('bo');
      phone(tester, tall);
      await pumpApp(tester);
      await openFromMas(tester);
      await tapRow(tester, withoutFile);
      final notice = find.text(ReglamentoPage.unavailable);
      expect(notice, findsOneWidget);
      expect(tester.getRect(notice).bottom,
          lessThan(tester.getRect(find.byType(AppBottomNav)).top));
      expect(launched, isEmpty);

      await tapRow(tester, withFile);
      expect(launched, [Uri.parse(withFile.url!)]);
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
      testWidgets('$who: Más abre el reglamento dentro de Más y "Volver" '
          'regresa', (tester) async {
        setUp();
        phone(tester, tall);
        await pumpApp(tester);
        await openFromMas(tester);

        expect(page, findsOneWidget);
        // Con la barra a la vista y Más activa (mockup).
        expect(find.byType(AppBottomNav), findsOneWidget);
        expect(selectedTab(tester), 'Más');
        // Lo mismo para todos los perfiles.
        expectRows(tester, docs);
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
      expect(find.byType(MasPage), findsOneWidget);

      await openFromMas(tester);
      await openTab(tester, 'Más');
      expect(page, findsNothing);
      expect(find.byType(MasPage), findsOneWidget);

      // Cambiar de pestaña conserva la pantalla y la búsqueda.
      await openFromMas(tester);
      await type(tester, 'senior');
      await openTab(tester, 'Tabla');
      await openTab(tester, 'Inicio');
      await tester.tap(find.descendant(
          of: find.byType(AppBottomNav), matching: find.text('Más')));
      await tester.pump();
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);
      expect(shownIds(tester), ['d7', 'd8']);
    });
  });

  group('tamaños y apariencia', () {
    for (final size in const [Size(320, 640), Size(1280, 800)]) {
      testWidgets('sin desbordes a ${size.width.toInt()} px', (tester) async {
        visitor('bo');
        phone(tester, size);
        await pumpApp(tester);
        await openFromMas(tester);
        expect(page, findsOneWidget);
        expect(tester.takeException(), isNull);

        final first = rowOf(docs.first.id);
        expect(tester.getRect(first).right, lessThanOrEqualTo(size.width));
        expect(tester.getSize(first).width,
            lessThanOrEqualTo(ReglamentoPage.maxContentWidth - 2 * AppSpacing.screen));

        for (var i = 0; i < 6; i++) {
          await tester.drag(
              find.descendant(of: page, matching: find.byType(ListView)),
              const Offset(0, -400));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        expect(rowOf(docs.last.id), findsOneWidget);

        await type(tester, 'ningun documento con este nombre');
        expect(noResults, findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('la tarjeta negra mide lo mismo en claro y en oscuro',
        (tester) async {
      phone(tester, tall);
      await pumpPage(tester);
      final light = tester.getRect(hero);
      await tester.pumpWidget(const SizedBox());
      await pumpPage(tester, brightness: Brightness.dark);
      final dark = tester.getRect(hero);
      expect(dark, light);
      // Texto de 2 + 2 líneas con el relleno de 16 (unos 104).
      expect(light.height, closeTo(104, 1));
    });

    testWidgets('a 1280 px el contenido se centra', (tester) async {
      phone(tester, const Size(1280, 2000));
      await pumpPage(tester);
      final row = tester.getRect(rowOf(docs.first.id));
      expect(row.width, ReglamentoPage.maxContentWidth - 2 * AppSpacing.screen);
      expect(row.center.dx, closeTo(640, 0.5));
      final heroRect = tester.getRect(hero);
      expect(heroRect.width, row.width);
      expect(heroRect.center.dx, closeTo(640, 0.5));
      expect(tester.getRect(search).center.dx, closeTo(640, 4.5));
    });

    for (final width in const [320.0, 390.0]) {
      testWidgets('letra 1,5 a ${width.toInt()} px: las filas crecen',
          (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        phone(tester, Size(width, 3200));
        await pumpPage(tester);
        expect(tester.takeException(), isNull);

        for (final d in docs) {
          final row = tester.getRect(rowOf(d.id));
          expect(row.height, greaterThanOrEqualTo(AppSizes.documentRow),
              reason: d.id);
          // Nombre y fecha dentro de su fila.
          for (final text in [d.title, ReglamentoPage.updatedLabel(d)]) {
            final r = tester.getRect(
                find.descendant(of: rowOf(d.id), matching: find.text(text)));
            expect(r.top, greaterThanOrEqualTo(row.top), reason: d.id);
            expect(r.bottom, lessThanOrEqualTo(row.bottom), reason: d.id);
            expect(r.right, lessThanOrEqualTo(row.right), reason: d.id);
          }
        }
        final heroTitle = tester.getRect(find.descendant(
            of: hero, matching: find.text(ReglamentoPage.heroBody)));
        expect(heroTitle.bottom, lessThanOrEqualTo(tester.getRect(hero).bottom));

        await type(tester, 'xyz');
        expect(noResults, findsOneWidget);
        expect(tester.takeException(), isNull);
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

      // Tarjeta negra con su borde por fuera, para separarse del fondo.
      final heroBox = tester.widget<Container>(hero);
      final heroDecoration = heroBox.decoration! as BoxDecoration;
      expect(heroDecoration.color, AppColors.dark.blackCard);
      expect(heroDecoration.border, AppBorders.blackCard(context));
      expect(
          tester
              .widget<Text>(find.descendant(
                  of: hero, matching: find.text(ReglamentoPage.heroTitle)))
              .style!
              .color,
          AppColors.dark.onHeader);

      // Filas sobre la superficie oscura, con el borde del tema.
      for (final d in docs) {
        final material = tester.widget<Material>(find
            .descendant(of: rowOf(d.id), matching: find.byType(Material))
            .first);
        expect(material.color, AppColors.dark.surface, reason: d.id);
        final shape = material.shape! as RoundedRectangleBorder;
        expect(shape.side.color, AppColors.dark.border, reason: d.id);
        final title = tester.widget<Text>(
            find.descendant(of: rowOf(d.id), matching: find.text(d.title)));
        expect(title.style!.color, AppColors.dark.text, reason: d.id);
        final date = tester.widget<Text>(find.descendant(
            of: rowOf(d.id),
            matching: find.text(ReglamentoPage.updatedLabel(d))));
        expect(date.style!.color, AppColors.dark.textMuted, reason: d.id);
      }
      // Cuadro del documento en amarillo suave oscuro.
      final box = tester.widget<Container>(find
          .ancestor(
              of: find.descendant(
                  of: rowOf(docs.first.id),
                  matching: find.byIcon(Icons.description_outlined)),
              matching: find.byType(Container))
          .first);
      expect((box.decoration! as BoxDecoration).color, AppColors.dark.brandSoft);

      // Aviso sin resultados en oscuro.
      await type(tester, 'xyz');
      expect(Theme.of(tester.element(noResults)).brightness, Brightness.dark);
      expect(
          tester
              .widget<Text>(find.descendant(
                  of: noResults,
                  matching: find.text(ReglamentoPage.noResultsTitle)))
              .style!
              .color,
          AppColors.dark.text);
      expect(tester.widget(noResults), isA<EmptyNotice>());
      expect(tester.takeException(), isNull);
    });
  });
}
