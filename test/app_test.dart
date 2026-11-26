import 'dart:async';

import 'package:anfa_chiguayante/core/config.dart';
import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/league_repository.dart';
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

  testWidgets('la etiqueta se apaga con la bandera', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: SampleDataBadge(enabled: false, child: Text('contenido')),
    ));
    expect(find.text('Datos de ejemplo'), findsNothing);
  });
}

/// Repositorio cuyos datos nunca llegan (la app queda cargando).
class _NeverLoads implements LeagueRepository {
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
