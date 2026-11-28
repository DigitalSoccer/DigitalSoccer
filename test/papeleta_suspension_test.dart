import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/core/session.dart';
import 'package:anfa_chiguayante/core/theme.dart';
import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/league_repository.dart';
import 'package:anfa_chiguayante/data/league_scope.dart';
import 'package:anfa_chiguayante/features/papeleta/papeleta_page.dart';
import 'package:anfa_chiguayante/features/papeleta/papeleta_parts.dart';
import 'package:anfa_chiguayante/shared/suspended_badge.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Etapa 4 (decisión de Diego): en la papeleta digital, un jugador
/// suspendido se puede marcar presente, pero su fila lleva la insignia
/// "Suspendido" para que el turno lo vea (la asociación lo revisa al
/// validar).
///
/// La papeleta pide los suspendidos de SU partido
/// (`LeagueData.suspendedForMatch`). La mayoría de las pruebas usan un
/// partido sin suspendidos reales y arman el caso con [_WithSuspended]; la
/// última abre un partido de la fecha en carga con un expulsado real en el
/// partido anterior de su equipo.
void main() {
  final data = LeagueData.fromJson(
    jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  final current = data.currentRound;
  List<Match> primera() => data.fixture(current, 'primera');
  // Sin suspendidos reales: las pruebas eligen a quién suspender.
  final pending = primera().firstWhere((m) =>
      m.status == MatchStatus.pendingReport &&
      data.suspendedForMatch(m.id, m.homeId).isEmpty &&
      data.suspendedForMatch(m.id, m.awayId).isEmpty);
  final sent = primera()
      .firstWhere((m) => m.status == MatchStatus.pendingValidation);
  final homeRoster = data.roster(pending.homeId, 'primera');
  // El de nombre más largo: el caso más justo para la insignia.
  final suspended = (homeRoster.map((r) => r.player).toList()
        ..sort((a, b) => b.name.length.compareTo(a.name.length)))
      .first;
  final other = homeRoster.firstWhere((r) => r.player.id != suspended.id).player;

  Finder byKey(String key) => find.byKey(ValueKey(key));
  Finder row(String playerId) => byKey('papeleta-jugador-$playerId');
  Finder inRow(String playerId, Finder f) =>
      find.descendant(of: row(playerId), matching: f);
  Finder rowButton(String playerId, String label) =>
      inRow(playerId, find.bySemanticsLabel(label));
  String presentCount(WidgetTester tester) =>
      tester.widget<Text>(byKey('papeleta-presentes')).data!;

  /// Solo la papeleta de [matchId] con la sesión de [profile] y los datos
  /// con [ids] suspendidos.
  Future<void> pumpPage(
    WidgetTester tester,
    String matchId,
    Set<String> ids, {
    String profile = 'turno',
    Brightness brightness = Brightness.light,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final d = _WithSuspended(data, ids);
    final session = SessionController();
    final acc = testAccount(profile);
    unawaited(session.login(d, acc['rut'] as String, acc['clave'] as String));
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(brightness),
        builder: (context, child) => SessionScope(
          controller: session,
          child: LeagueScope(
            data: d,
            repository: _TestRepository(d),
            child: child!,
          ),
        ),
        home: PapeletaPage(matchId: matchId),
      ),
    );
    await tester.pumpAndSettle();
  }

  const tall = Size(390, 2400);

  test('la fila de solo lectura anuncia "suspendido"', () {
    const entry = LineupEntry(
      playerId: 'x',
      number: 7,
      name: 'Juan Pérez A.',
      present: true,
      goals: 1,
      yellow: false,
      red: false,
      suspended: true,
    );
    expect(entry.readOnlyLabel, '7, Juan Pérez A., suspendido, presente, 1 gol');
  });

  testWidgets('turno: la fila del suspendido lleva la insignia y se puede '
      'marcar presente', (tester) async {
    final handle = tester.ensureSemantics();
    phone(tester, tall);
    await pumpPage(tester, pending.id, {suspended.id});

    // La insignia, solo en su fila.
    expect(inRow(suspended.id, find.byType(SuspendedBadge)), findsOneWidget);
    expect(inRow(suspended.id, find.text('Suspendido')), findsOneWidget);
    expect(inRow(other.id, find.byType(SuspendedBadge)), findsNothing);
    expect(find.byType(SuspendedBadge), findsOneWidget);

    // El lector de pantalla lo anuncia en la fila.
    expect(
      inRow(suspended.id,
          find.bySemanticsLabel(RegExp('${RegExp.escape(suspended.name)}.*Suspendido',
              dotAll: true))),
      findsOneWidget,
    );

    // Parte presente, como los demás, y se puede marcar y desmarcar.
    final total = homeRoster.length;
    expect(presentCount(tester), '$total de $total presentes');
    final presence = rowButton(suspended.id, 'Asistencia');
    expect(tester.getSemantics(presence),
        isSemantics(isToggled: true, hasToggledState: true, isButton: true,
            isEnabled: true, hasEnabledState: true, hasTapAction: true));
    await tester.tap(presence);
    await tester.pumpAndSettle();
    expect(presentCount(tester), '${total - 1} de $total presentes');
    await tester.tap(presence);
    await tester.pumpAndSettle();
    expect(presentCount(tester), '$total de $total presentes');
    expect(tester.getSemantics(presence),
        isSemantics(isToggled: true, hasToggledState: true, isButton: true,
            isEnabled: true, hasEnabledState: true, hasTapAction: true));

    // Presente, también se le marcan goles; la insignia sigue.
    await tester.tap(rowButton(suspended.id, 'Sumar gol'));
    await tester.pumpAndSettle();
    expect(
        tester.getSemantics(rowButton(suspended.id, 'Sumar gol')).value, '1');
    expect(inRow(suspended.id, find.byType(SuspendedBadge)), findsOneWidget);
    expect(byKey('papeleta-enviar'), findsOneWidget);
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('sin suspendidos no hay insignias', (tester) async {
    phone(tester, tall);
    await pumpPage(tester, pending.id, const {});
    expect(find.byType(SuspendedBadge), findsNothing);
  });

  for (final profile in ['turno', 'admin']) {
    testWidgets('$profile: en solo lectura la fila dice "suspendido"',
        (tester) async {
      final handle = tester.ensureSemantics();
      final sheet = data.scoresheet(sent.id)!;
      final line = sheet.home.firstWhere((l) => l.present);
      final p = data.player(line.playerId)!;
      phone(tester, tall);
      await pumpPage(tester, sent.id, {p.id}, profile: profile);

      expect(byKey('papeleta-enviada'), findsOneWidget);
      expect(inRow(p.id, find.byType(SuspendedBadge)), findsOneWidget);
      expect(
        inRow(
            p.id,
            find.bySemanticsLabel(
                RegExp('^${p.number}, ${RegExp.escape(p.name)}, suspendido, '
                    'presente'))),
        findsOneWidget,
      );
      handle.dispose();
    });
  }

  group('tamaños', () {
    for (final (width, scale) in const [
      (320.0, 1.0),
      (320.0, 1.5),
      (390.0, 1.5),
      (1280.0, 1.0),
    ]) {
      testWidgets('sin desbordes a ${width.toInt()} px y letra $scale',
          (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        phone(tester, Size(width, 3200));
        await pumpPage(tester, pending.id, {suspended.id});
        expect(tester.takeException(), isNull);

        // La insignia queda dentro de la tabla y bajo el nombre; los
        // botones de la fila, dentro de la tabla.
        final table = tester.getRect(byKey('papeleta-jugadores'));
        final badge =
            tester.getRect(inRow(suspended.id, find.byType(SuspendedBadge)));
        final name = tester.getRect(inRow(suspended.id, find.text(suspended.name)));
        expect(badge.left, greaterThanOrEqualTo(table.left));
        expect(badge.right, lessThanOrEqualTo(table.right));
        expect(badge.top, greaterThanOrEqualTo(name.bottom));
        expect(badge.left, closeTo(name.left, 0.5));
        final red = tester.getRect(rowButton(suspended.id, 'Tarjeta roja'));
        expect(red.right, lessThanOrEqualTo(table.right));
        expect(tester.getRect(row(suspended.id)).contains(badge.center), isTrue);
      });
    }
  });

  testWidgets('datos de muestra: el expulsado en el partido anterior lleva '
      'la insignia en la papeleta de la fecha en carga', (tester) async {
    // p1477 (Primera, Unión Angamos–El Valle): ua-primera-3 fue expulsado en
    // el último partido validado de su equipo (fecha 20).
    final real = data.match('p1477')!;
    expect(real.status, MatchStatus.pendingReport);
    final ids = data.suspendedForMatch(real.id, real.homeId);
    expect(ids, {'ua-primera-3'});
    phone(tester, tall);
    // Sin suspendidos agregados: solo los calculados desde los partidos.
    await pumpPage(tester, real.id, const {});

    expect(inRow('ua-primera-3', find.byType(SuspendedBadge)), findsOneWidget);
    expect(inRow('ua-primera-3', find.text('Suspendido')), findsOneWidget);
    expect(find.byType(SuspendedBadge), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('modo oscuro: la insignia del detalle del equipo',
      (tester) async {
    phone(tester, tall);
    await pumpPage(tester, pending.id, {suspended.id},
        brightness: Brightness.dark);
    final box = tester.widget<Container>(find
        .descendant(
            of: inRow(suspended.id, find.byType(SuspendedBadge)),
            matching: find.byType(Container))
        .first);
    final decoration = box.decoration! as BoxDecoration;
    expect(decoration.color, AppColors.dark.blackCard);
    expect((decoration.border! as Border).top.color,
        AppColors.dark.blackCardBorder);
    expect(
        tester
            .widget<Text>(inRow(suspended.id, find.text('Suspendido')))
            .style!
            .color,
        AppColors.dark.brand);
    expect(tester.takeException(), isNull);
  });
}

/// Los datos de muestra con [ids] suspendidos además de los calculados.
class _WithSuspended extends LeagueData {
  final Set<String> ids;

  _WithSuspended(LeagueData d, this.ids)
      : super(
          season: d.season,
          validatedRounds: d.validatedRounds,
          currentRound: d.currentRound,
          series: d.series,
          clubs: d.clubs,
          rounds: d.rounds,
          matches: d.matches,
          players: d.players,
          news: d.news,
          documents: d.documents,
          users: d.users,
          benefits: d.benefits,
        );

  @override
  Set<String> suspendedForMatch(String matchId, String clubId) => {
        ...super.suspendedForMatch(matchId, clubId),
        for (final id in ids)
          if (player(id) case final p?
              when p.clubId == clubId &&
                  p.serieId == match(matchId)?.serieId)
            id,
      };
}

/// Repositorio de prueba con datos fijos (sin envíos).
class _TestRepository with NoScoresheets implements LeagueRepository {
  final LeagueData data;

  _TestRepository(this.data);

  @override
  Future<LeagueData> load() => SynchronousFuture(data);

  @override
  Future<List<Match>> fixture(int round, String serieId) =>
      SynchronousFuture(data.fixture(round, serieId));

  @override
  Future<List<StandingRow>> standings(String serieId) =>
      SynchronousFuture(data.standings(serieId));

  @override
  Future<List<NewsItem>> news([NewsType? type]) =>
      SynchronousFuture(data.newsOf(type));
}
