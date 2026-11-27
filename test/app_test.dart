import 'dart:async';

import 'package:anfa_chiguayante/core/config.dart';
import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/league_repository.dart';
import 'package:anfa_chiguayante/features/equipos/equipos_page.dart';
import 'package:anfa_chiguayante/features/mas/mas_page.dart';
import 'package:anfa_chiguayante/features/noticias/noticias_page.dart';
import 'package:anfa_chiguayante/features/partidos/partidos_page.dart';
import 'package:anfa_chiguayante/features/reglamento/reglamento_page.dart';
import 'package:anfa_chiguayante/features/tabla/tabla_page.dart';
import 'package:anfa_chiguayante/shared/app_bottom_nav.dart';
import 'package:anfa_chiguayante/main.dart';
import 'package:anfa_chiguayante/shared/sample_data_badge.dart';
import 'package:anfa_chiguayante/shared/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('la app carga los datos de muestra y muestra la etiqueta',
      (tester) async {
    phone(tester);
    await pumpApp(tester);

    expect(find.text('Ingresa a tu cuenta'), findsOneWidget);
    expect(kUsingSampleData, isTrue);
    expect(find.text('Datos de ejemplo'), findsOneWidget);
  });

  testWidgets('el esqueleto de carga no se desborda a 320×480',
      (tester) async {
    phone(tester, const Size(320, 480));
    // Datos que nunca llegan: la app queda en el esqueleto.
    await tester.pumpWidget(LigaSurApp(repository: _NeverLoads()));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(SkeletonList), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('la etiqueta no tapa el título', () {
    final badge = find.byKey(const ValueKey('datos-de-ejemplo'));

    Future<void> openTab(WidgetTester tester, String label) async {
      await tester.tap(find.descendant(
          of: find.byType(AppBottomNav), matching: find.text(label)));
      await tester.pumpAndSettle();
    }

    Future<void> openInMas(WidgetTester tester, String item) async {
      await openTab(tester, 'Más');
      final entry =
          find.descendant(of: find.byType(MasPage), matching: find.text(item));
      await tester.ensureVisible(entry);
      await tester.pumpAndSettle();
      await tester.tap(entry);
      await tester.pumpAndSettle();
    }

    // Pantalla, cómo se abre y su título.
    final screens = <String, (Type, Future<void> Function(WidgetTester), String)>{
      'Reglamento': (
        ReglamentoPage,
        (t) => openInMas(t, 'Reglamento'),
        'Reglamento',
      ),
      'Noticias': (
        NoticiasPage,
        (t) => openInMas(t, 'Noticias y anuncios'),
        'Noticias y anuncios',
      ),
      'Partidos': (PartidosPage, (t) => openTab(t, 'Partidos'), 'Partidos'),
      'Equipos': (EquiposPage, (t) => openTab(t, 'Equipos'), 'Equipos'),
      'Tabla': (TablaPage, (t) => openTab(t, 'Tabla'), 'Clasificación'),
    };

    for (final (width, scale) in const [(390.0, 1.0), (320.0, 1.0), (320.0, 1.5)]) {
      for (final MapEntry(key: name, value: (type, open, title))
          in screens.entries) {
        testWidgets('$name a ${width.toInt()} px, letra $scale',
            (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue);
          SharedPreferences.setMockInitialValues(
              {'session_kind': 'visitor', 'session_club': 'bo'});
          phone(tester, Size(width, 800));
          await pumpApp(tester);
          await open(tester);

          final page = find.byType(type);
          expect(page, findsOneWidget);
          expect(badge, findsOneWidget);
          final titleRect = tester.getRect(
              find.descendant(of: page, matching: find.text(title)).first);
          final badgeRect = tester.getRect(badge);
          expect(badgeRect.overlaps(titleRect), isFalse,
              reason: '$badgeRect / $titleRect');
          // La etiqueta va en su franja, sobre la cabecera.
          expect(badgeRect.bottom, lessThanOrEqualTo(titleRect.top));
          final back = find.descendant(
              of: page, matching: find.bySemanticsLabel('Volver'));
          if (back.evaluate().isNotEmpty) {
            expect(badgeRect.overlaps(tester.getRect(back)), isFalse);
          }
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('sin la etiqueta la cabecera queda como el mockup',
        (tester) async {
      phone(tester);
      Future<double> titleTop(bool enabled) async {
        await tester.pumpWidget(MaterialApp(
          home: SampleDataBadge(
            enabled: enabled,
            child: Builder(
              builder: (context) => Padding(
                padding:
                    EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
                child: const Align(
                    alignment: Alignment.topLeft, child: Text('Título')),
              ),
            ),
          ),
        ));
        return tester.getRect(find.text('Título')).top;
      }

      expect(await titleTop(false), 0);
      final reserved = await titleTop(true);
      expect(reserved, greaterThan(0));
      expect(tester.getRect(badge).bottom, lessThanOrEqualTo(reserved));
    });
  });

  testWidgets('la etiqueta se apaga con la bandera', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: SampleDataBadge(enabled: false, child: Text('contenido')),
    ));
    expect(find.text('Datos de ejemplo'), findsNothing);
  });
}

/// Repositorio cuyos datos nunca llegan (la app queda cargando).
class _NeverLoads with NoScoresheets implements LeagueRepository {
  @override
  Future<LeagueData> load() => Completer<LeagueData>().future;

  @override
  Future<List<Match>> fixture(int round, String serieId) =>
      Completer<List<Match>>().future;

  @override
  Future<List<StandingRow>> standings(String serieId) =>
      Completer<List<StandingRow>>().future;

  @override
  Future<List<NewsItem>> news([NewsType? type]) =>
      Completer<List<NewsItem>>().future;
}
