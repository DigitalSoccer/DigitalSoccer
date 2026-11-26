import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/core/business_rules.dart';
import 'package:anfa_chiguayante/core/session.dart';
import 'package:anfa_chiguayante/core/theme.dart';
import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/league_repository.dart';
import 'package:anfa_chiguayante/data/league_scope.dart';
import 'package:anfa_chiguayante/features/club/club_page.dart';
import 'package:anfa_chiguayante/features/equipos/equipos_page.dart';
import 'package:anfa_chiguayante/features/jugador/jugador_page.dart';
import 'package:anfa_chiguayante/features/mas/mas_page.dart';
import 'package:anfa_chiguayante/shared/app_bottom_nav.dart';
import 'package:anfa_chiguayante/shared/coming_soon.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Etapa 3: perfil de jugador (mockup "Jugador"), con la diferencia entre
/// suscriptor, jugador sin suscripción y perfil ajeno.
void main() {
  final data = LeagueData.fromJson(
    jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
        as Map<String, dynamic>,
  );

  UserAccount accountOf(Profile p) =>
      data.users.firstWhere((u) => u.profile == p);
  final subscriber = accountOf(Profile.subscriber);
  final freePlayer = accountOf(Profile.player);
  final turno = accountOf(Profile.turno);
  final admin = accountOf(Profile.admin);

  // Jugador suspendido para la próxima fecha (Maestranza, Segunda).
  const suspendedId = 'me-segunda-1';

  final page = find.byType(JugadorPage);
  Finder inPage(Finder f) => find.descendant(of: page, matching: f);
  Finder zone(String key) => inPage(find.byKey(ValueKey(key)));
  Finder inZone(String key, Finder f) =>
      find.descendant(of: zone(key), matching: f);

  final nav = find.byType(AppBottomNav);
  String selectedTab(WidgetTester tester) {
    final bar = tester.widget<AppBottomNav>(nav);
    return bar.items[bar.selectedIndex].label;
  }

  // Pantalla alta: todo el perfil queda construido.
  const tall = Size(390, 2000);

  // -------------------------------------------------------------------------
  // La pantalla sola, con la sesión que pide la prueba.

  Future<void> pumpProfile(
    WidgetTester tester,
    String playerId, {
    UserAccount? account,
    Profile? viewAs,
    String? visitorClub,
    Brightness brightness = Brightness.light,
    LeagueData? league,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final session = SessionController();
    // La sesión queda puesta al instante; el guardado termina después.
    if (account == null) {
      unawaited(session.enterAsVisitor(visitorClub));
    } else {
      unawaited(session.login(league ?? data, account.rut, account.password));
      if (viewAs != null) unawaited(session.viewAs(viewAs));
    }
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(brightness),
        home: SessionScope(
          controller: session,
          child: LeagueScope(
            data: league ?? data,
            repository: _TestRepository(league ?? data),
            child: JugadorPage(playerId: playerId),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  // -------------------------------------------------------------------------
  // La app completa.

  void prefsAccount(UserAccount a, {Profile? viewAs, bool dark = false}) =>
      SharedPreferences.setMockInitialValues({
        'session_kind': 'account',
        'session_rut': a.rut,
        'session_view': ?viewAs?.name,
        if (dark) 'appearance': 'dark',
      });

  void prefsVisitor(String clubId) => SharedPreferences.setMockInitialValues({
        'session_kind': 'visitor',
        'session_club': clubId,
      });

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(find.descendant(of: nav, matching: find.text(label)));
    await tester.pumpAndSettle();
  }

  /// Más → "Mi perfil de jugador".
  Future<void> openMyProfile(WidgetTester tester) async {
    await openTab(tester, 'Más');
    await tester.tap(find.text('Mi perfil de jugador'));
    await tester.pumpAndSettle();
  }

  /// Equipos → club → serie del jugador → su fila del plantel.
  Future<void> openFromRoster(WidgetTester tester, String playerId) async {
    final player = data.player(playerId)!;
    await openTab(tester, 'Equipos');
    final card = find.descendant(
      of: find.byType(EquiposPage),
      matching: find.byKey(ValueKey('equipo-${player.clubId}')),
    );
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();

    final club = find.byType(ClubPage);
    final chip = find.descendant(
      of: club,
      matching: find.text(data.serie(player.serieId)!.name),
    );
    await tester.ensureVisible(chip.first);
    await tester.pumpAndSettle();
    await tester.tap(chip.first);
    await tester.pumpAndSettle();

    final row = find.descendant(
      of: club,
      matching: find.byKey(ValueKey('jugador-$playerId')),
    );
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  // -------------------------------------------------------------------------
  // Lo que se ve.

  String statValue(WidgetTester tester, String key) => tester
      .widget<Text>(inZone('jugador-$key', find.byType(Text)).first)
      .data!;

  /// Las cuatro cifras cuadran con `playerStats`.
  void expectStats(WidgetTester tester, String playerId) {
    final s = data.playerStats(playerId);
    expect(statValue(tester, 'partidos'), '${s.matches}', reason: playerId);
    expect(statValue(tester, 'goles'), '${s.goals}', reason: playerId);
    expect(statValue(tester, 'amarillas'), '${s.yellows}', reason: playerId);
    expect(statValue(tester, 'rojas'), '${s.reds}', reason: playerId);
    for (final label in ['PARTIDOS', 'GOLES', 'AMARILLAS', 'ROJAS']) {
      expect(inPage(find.text(label)), findsOneWidget);
    }
  }

  /// Cabecera: serie, nombre y club del jugador, dentro de la tarjeta.
  void expectHeader(String playerId) {
    final p = data.player(playerId)!;
    expect(
      inZone('jugador-tarjeta', find.text(p.name)),
      findsOneWidget,
    );
    expect(
      inZone(
        'jugador-tarjeta',
        find.text(data.serie(p.serieId)!.name.toUpperCase()),
      ),
      findsOneWidget,
    );
    expect(
      inZone('jugador-club', find.text(data.club(p.clubId)!.name)),
      findsOneWidget,
    );
    // El número no está en el mockup: no se muestra.
    expect(inZone('jugador-tarjeta', find.text('${p.number}')), findsNothing);
  }

  void expectFull(WidgetTester tester, String playerId) {
    expectHeader(playerId);
    expectStats(tester, playerId);
    final recent = JugadorPage.recentAttendance(data.playerStats(playerId));
    expect(zone('jugador-asistencia'), findsOneWidget);
    expect(zone('jugador-asistencia-bloqueada'), findsNothing);
    expect(
      tester.widget<Text>(zone('jugador-asistencia-total')).data,
      JugadorPage.attendanceText(recent),
    );
    for (final (round, _) in recent) {
      expect(
        inZone('jugador-fecha-$round', find.text('F$round')),
        findsOneWidget,
      );
    }
    expect(inPage(find.text(JugadorPage.benefitsTitle)), findsOneWidget);
    for (final b in data.profileBenefits) {
      expect(inZone('beneficio-${b.id}', find.text(b.title!)), findsOneWidget);
      expect(inZone('beneficio-${b.id}', find.text(b.detail!)), findsOneWidget);
    }
    expect(zone('jugador-suscribirse'), findsNothing);
  }

  void expectLocked(WidgetTester tester, String playerId) {
    expectHeader(playerId);
    expectStats(tester, playerId);
    // Asistencia atenuada, sin datos reales: ni conteo ni fechas.
    expect(zone('jugador-asistencia-bloqueada'), findsOneWidget);
    expect(zone('jugador-asistencia'), findsNothing);
    expect(zone('jugador-asistencia-total'), findsNothing);
    expect(inPage(find.textContaining(RegExp(r'^F\d+$'))), findsNothing);
    expect(
      inZone('jugador-asistencia-bloqueada', find.byIcon(Icons.lock_outline_rounded)),
      findsOneWidget,
    );
    final dimmed = find.ancestor(
      of: zone('jugador-asistencia-bloqueada'),
      matching: find.byType(Opacity),
    );
    expect(tester.widget<Opacity>(dimmed.first).opacity, AppOpacity.locked);
    // Beneficios atenuados y la invitación.
    expect(inPage(find.text(JugadorPage.lockedBenefitsTitle)), findsOneWidget);
    expect(inPage(find.text(JugadorPage.benefitsTitle)), findsNothing);
    expect(
      tester
          .widget<Opacity>(find
              .ancestor(of: zone('jugador-beneficios'), matching: find.byType(Opacity))
              .first)
          .opacity,
      AppOpacity.locked,
    );
    expect(
      inZone('jugador-suscribirse', find.text(r'Hazte suscriptor por $1.000')),
      findsOneWidget,
    );
  }

  void expectPublic(WidgetTester tester, String playerId) {
    expectHeader(playerId);
    expectStats(tester, playerId);
    expect(zone('jugador-asistencia'), findsNothing);
    expect(zone('jugador-asistencia-bloqueada'), findsNothing);
    expect(inPage(find.text('Asistencia')), findsNothing);
    expect(zone('jugador-beneficios'), findsNothing);
    expect(zone('jugador-suscribirse'), findsNothing);
    expect(inPage(find.textContaining('suscri')), findsNothing);
  }

  // -------------------------------------------------------------------------

  test('las cuentas de prueba tienen el estado que usan las pruebas', () {
    expect(subscriber.subscribed, isTrue);
    expect(freePlayer.subscribed, isFalse);
    expect(turno.subscribed, isFalse);
    expect(turno.playerId, isNotNull);
    expect(admin.playerId, isNull);
    expect(data.isSuspended(suspendedId), isTrue);
    expect(data.isSuspended(subscriber.playerId!), isFalse);
    expect(data.profileBenefits, hasLength(3));
    expect(BusinessRules.playerSubscription, 1000);
  });

  group('perfil propio', () {
    testWidgets('suscriptor: el mockup completo', (tester) async {
      phone(tester, tall);
      await pumpProfile(tester, subscriber.playerId!, account: subscriber);
      expectFull(tester, subscriber.playerId!);
      expect(zone('jugador-suspendido'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('suscriptor: asistencia de las últimas 10 fechas', (
      tester,
    ) async {
      phone(tester, tall);
      final id = subscriber.playerId!;
      await pumpProfile(tester, id, account: subscriber);
      final all = data.playerStats(id).attendance;
      expect(all.length, greaterThan(JugadorPage.attendanceRounds));
      final recent = all.sublist(all.length - JugadorPage.attendanceRounds);
      expect(JugadorPage.recentAttendance(data.playerStats(id)), recent);
      // Las anteriores no aparecen.
      for (final (round, _) in all.take(all.length - recent.length)) {
        expect(zone('jugador-fecha-$round'), findsNothing);
      }
      final present = recent.where((r) => r.$2).length;
      expect(
        tester.widget<Text>(zone('jugador-asistencia-total')).data,
        '$present de ${recent.length} fechas',
      );
      // El conteo va pegado a la derecha de la tarjeta (space-between).
      expect(
        tester.getRect(zone('jugador-asistencia')).right -
            tester.getRect(zone('jugador-asistencia-total')).right,
        moreOrLessEquals(AppSpacing.lg + AppSizes.cardBorder, epsilon: 0.5),
      );
      // Cada cuadro: relleno si asistió, con borde si no.
      for (final (round, attended) in recent) {
        final box = tester.widget<Container>(
          inZone('jugador-fecha-$round', find.byType(Container)).first,
        );
        final deco = box.decoration! as BoxDecoration;
        expect(deco.color, attended ? AppColors.light.inverse : AppColors.light.surface);
        expect(deco.border == null, attended, reason: 'F$round');
      }
    });

    testWidgets('suscriptor: un beneficio lleva a Suscripción', (tester) async {
      phone(tester, tall);
      await pumpProfile(tester, subscriber.playerId!, account: subscriber);
      await tester.tap(zone('beneficio-${data.profileBenefits.first.id}'));
      await tester.pumpAndSettle();
      final soon = find.byType(ComingSoon);
      expect(tester.widget<ComingSoon>(soon).title, 'Suscripción');
    });

    testWidgets('jugador sin suscripción: lo básico y la invitación', (
      tester,
    ) async {
      phone(tester, tall);
      await pumpProfile(tester, freePlayer.playerId!, account: freePlayer);
      expectLocked(tester, freePlayer.playerId!);

      // Lo atenuado no se toca; la invitación lleva a Suscripción.
      await tester.tap(
        zone('beneficio-${data.profileBenefits.first.id}'),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(find.byType(ComingSoon), findsNothing);

      await tester.tap(zone('jugador-suscribirse'));
      await tester.pumpAndSettle();
      final soon = find.byType(ComingSoon);
      expect(tester.widget<ComingSoon>(soon).title, 'Suscripción');
      expect(tester.widget<ComingSoon>(soon).pushed, isTrue);
    });

    testWidgets('turno que es jugador, sin suscripción: bloqueado', (
      tester,
    ) async {
      phone(tester, tall);
      await pumpProfile(tester, turno.playerId!, account: turno);
      expectLocked(tester, turno.playerId!);
    });

    testWidgets('el propio abierto desde el plantel también es el propio', (
      tester,
    ) async {
      prefsAccount(subscriber);
      phone(tester, tall);
      await pumpApp(tester);
      await openFromRoster(tester, subscriber.playerId!);
      expect(selectedTab(tester), 'Equipos');
      expectFull(tester, subscriber.playerId!);
    });
  });

  group('Más → Mi perfil', () {
    for (final (who, account, full) in [
      ('suscriptor', subscriber, true),
      ('jugador sin suscripción', freePlayer, false),
      ('turno-jugador', turno, false),
    ]) {
      testWidgets('$who: abre su perfil dentro de Más y vuelve', (
        tester,
      ) async {
        prefsAccount(account);
        phone(tester, tall);
        await pumpApp(tester);
        await openTab(tester, 'Más');
        expect(
          find.text(full
              ? MasPage.profileSubscribed
              : MasPage.profileUnsubscribed),
          findsOneWidget,
        );
        await tester.tap(find.text('Mi perfil de jugador'));
        await tester.pumpAndSettle();

        expect(page, findsOneWidget);
        expect(tester.widget<JugadorPage>(page).playerId, account.playerId);
        // Con la barra a la vista y Más activa (mockup).
        expect(selectedTab(tester), 'Más');
        expect(nav.hitTestable(), findsOneWidget);
        if (full) {
          expectFull(tester, account.playerId!);
        } else {
          expectLocked(tester, account.playerId!);
        }
        // El mockup Jugador no tiene elementos de cuenta.
        expect(inPage(find.text('VER LA APP COMO')), findsNothing);
        expect(inPage(find.text('Cerrar sesión')), findsNothing);

        await tester.tap(find.bySemanticsLabel('Volver'));
        await tester.pumpAndSettle();
        expect(page, findsNothing);
        expect(find.text('Mi perfil de jugador'), findsOneWidget);
      });
    }

    testWidgets('tocar Más en la barra vuelve al menú', (tester) async {
      prefsAccount(subscriber);
      phone(tester);
      await pumpApp(tester);
      await openMyProfile(tester);
      expect(page, findsOneWidget);
      await openTab(tester, 'Más');
      expect(page, findsNothing);
      expect(find.text('Mi perfil de jugador'), findsOneWidget);
    });

    testWidgets('el administrador no tiene "Mi perfil"', (tester) async {
      prefsAccount(admin);
      phone(tester);
      await pumpApp(tester);
      await openTab(tester, 'Más');
      expect(find.text('Mi perfil de jugador'), findsNothing);
    });
  });

  group('perfil ajeno (solo lo público)', () {
    testWidgets('visitante desde el plantel', (tester) async {
      final id = turno.playerId!;
      prefsVisitor('bo');
      phone(tester, tall);
      await pumpApp(tester);
      await openFromRoster(tester, id);
      expect(selectedTab(tester), 'Equipos');
      expectPublic(tester, id);
    });

    testWidgets('administrador desde el plantel', (tester) async {
      final id = subscriber.playerId!;
      prefsAccount(admin);
      phone(tester, tall);
      await pumpApp(tester);
      await openFromRoster(tester, id);
      expectPublic(tester, id);
    });

    testWidgets('suscriptor que mira a otro jugador', (tester) async {
      phone(tester, tall);
      await pumpProfile(tester, freePlayer.playerId!, account: subscriber);
      expectPublic(tester, freePlayer.playerId!);
    });

    testWidgets('jugador sin suscripción que mira al suscriptor', (
      tester,
    ) async {
      phone(tester, tall);
      await pumpProfile(tester, subscriber.playerId!, account: freePlayer);
      expectPublic(tester, subscriber.playerId!);
    });

    testWidgets('visitante sin club', (tester) async {
      phone(tester, tall);
      await pumpProfile(tester, subscriber.playerId!);
      expectPublic(tester, subscriber.playerId!);
    });
  });

  group('"Ver la app como"', () {
    testWidgets('jugador sin suscripción como Suscriptor: completo (demo)', (
      tester,
    ) async {
      phone(tester, tall);
      await pumpProfile(
        tester,
        freePlayer.playerId!,
        account: freePlayer,
        viewAs: Profile.subscriber,
      );
      expectFull(tester, freePlayer.playerId!);
    });

    testWidgets('turno como Suscriptor: completo (demo)', (tester) async {
      phone(tester, tall);
      await pumpProfile(
        tester,
        turno.playerId!,
        account: turno,
        viewAs: Profile.subscriber,
      );
      expectFull(tester, turno.playerId!);
    });

    testWidgets('suscriptor como Turno: su suscripción real (completo)', (
      tester,
    ) async {
      phone(tester, tall);
      await pumpProfile(
        tester,
        subscriber.playerId!,
        account: subscriber,
        viewAs: Profile.turno,
      );
      expectFull(tester, subscriber.playerId!);
    });

    testWidgets('jugador sin suscripción como Turno: bloqueado (real)', (
      tester,
    ) async {
      phone(tester, tall);
      await pumpProfile(
        tester,
        freePlayer.playerId!,
        account: freePlayer,
        viewAs: Profile.turno,
      );
      expectLocked(tester, freePlayer.playerId!);
    });

    testWidgets('el ajeno sigue público aunque se vea como Suscriptor', (
      tester,
    ) async {
      phone(tester, tall);
      await pumpProfile(
        tester,
        suspendedId,
        account: freePlayer,
        viewAs: Profile.subscriber,
      );
      expectPublic(tester, suspendedId);
    });

    testWidgets('Más cambia el subtítulo de "Mi perfil" con el modo', (
      tester,
    ) async {
      prefsAccount(turno);
      phone(tester, tall);
      await pumpApp(tester);
      await openTab(tester, 'Más');
      expect(find.text(MasPage.profileUnsubscribed), findsOneWidget);

      await tester.tap(find.text('Suscriptor').first);
      await tester.pumpAndSettle();
      expect(find.text(MasPage.profileSubscribed), findsOneWidget);
      await tester.tap(find.text('Mi perfil de jugador'));
      await tester.pumpAndSettle();
      expectFull(tester, turno.playerId!);
    });
  });

  group('cifras', () {
    testWidgets('cuadran con playerStats para varios jugadores', (
      tester,
    ) async {
      phone(tester, tall);
      // Las cuentas, el suspendido y el goleador y el más amonestado de la
      // liga (cifras distintas de cero).
      final scorer = data.players.reduce((a, b) =>
          data.playerStats(a.id).goals >= data.playerStats(b.id).goals ? a : b);
      final booked = data.players.reduce((a, b) =>
          data.playerStats(a.id).yellows >= data.playerStats(b.id).yellows
              ? a
              : b);
      final ids = {
        subscriber.playerId!,
        freePlayer.playerId!,
        turno.playerId!,
        suspendedId,
        scorer.id,
        booked.id,
      };
      expect(data.playerStats(scorer.id).goals, greaterThan(0));
      for (final id in ids) {
        await pumpProfile(tester, id, account: subscriber);
        expectStats(tester, id);
      }
    });
  });

  group('suspensión', () {
    testWidgets('el suspendido muestra el aviso dentro de su tarjeta', (
      tester,
    ) async {
      phone(tester, tall);
      await pumpProfile(tester, suspendedId, visitorClub: 'me');
      expect(
        inZone('jugador-tarjeta', find.text(JugadorPage.suspendedNotice)),
        findsOneWidget,
      );
      expect(data.playerStats(suspendedId).suspended, isTrue);
      expect(data.playerStats(suspendedId).reds, greaterThan(0));
      expectPublic(tester, suspendedId);
      // El aviso va bajo el nombre.
      expect(
        tester.getTopLeft(zone('jugador-suspendido')).dy,
        greaterThan(tester.getBottomLeft(zone('jugador-nombre')).dy),
      );
    });

    testWidgets('quien no está suspendido no lo muestra', (tester) async {
      phone(tester, tall);
      await pumpProfile(tester, subscriber.playerId!, account: subscriber);
      expect(zone('jugador-suspendido'), findsNothing);
      expect(inPage(find.text(JugadorPage.suspendedNotice)), findsNothing);
    });
  });

  group('casos límite', () {
    LeagueData edited(void Function(Map<String, dynamic> json) edit) {
      final json =
          jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
              as Map<String, dynamic>;
      edit(json);
      return LeagueData.fromJson(json);
    }

    test('conteo de la asistencia en singular y plural', () {
      expect(JugadorPage.attendanceText(const [(3, true)]), '1 de 1 fecha');
      expect(
        JugadorPage.attendanceText(const [(3, true), (4, false)]),
        '1 de 2 fechas',
      );
    });

    testWidgets('suscriptor cuyo equipo aún no juega: sin fechas', (
      tester,
    ) async {
      final id = subscriber.playerId!;
      final serieId = data.player(id)!.serieId;
      // Ningún partido validado en su serie (solo para la prueba).
      final league = edited((json) {
        for (final m in (json['partidos'] as List).cast<Map<String, dynamic>>()) {
          if (m['serie'] == serieId) m['estado'] = 'programado';
        }
      });
      expect(league.playerStats(id).attendance, isEmpty);
      phone(tester);
      await pumpProfile(tester, id, account: subscriber, league: league);
      expect(
        inZone('jugador-asistencia', find.text(JugadorPage.noRounds)),
        findsOneWidget,
      );
      expect(inPage(find.text('Asistió')), findsNothing);
      for (final key in ['partidos', 'goles', 'amarillas', 'rojas']) {
        expect(statValue(tester, key), '0');
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin beneficios en los datos: el suscriptor no ve la '
        'sección; sin suscripción queda la invitación', (tester) async {
      final league = edited((json) => json['beneficios'] = <Object>[]);
      phone(tester, tall);
      await pumpProfile(
        tester,
        subscriber.playerId!,
        account: subscriber,
        league: league,
      );
      expect(zone('jugador-asistencia'), findsOneWidget);
      expect(zone('jugador-beneficios'), findsNothing);

      await pumpProfile(
        tester,
        freePlayer.playerId!,
        account: freePlayer,
        league: league,
      );
      expect(zone('jugador-beneficios'), findsNothing);
      expect(zone('jugador-suscribirse'), findsOneWidget);
    });
  });

  testWidgets('un jugador que no existe muestra el aviso', (tester) async {
    phone(tester);
    await pumpProfile(tester, 'no-existe', account: subscriber);
    expect(zone('jugador-no-encontrado'), findsOneWidget);
    expect(inPage(find.text(JugadorPage.notFound)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('modo oscuro: colores del tema y sin errores', (tester) async {
    prefsAccount(subscriber, dark: true);
    phone(tester, tall);
    await pumpApp(tester);
    await openMyProfile(tester);
    expect(Theme.of(tester.element(page)).brightness, Brightness.dark);
    expect(tester.takeException(), isNull);

    final card = tester.widget<Container>(zone('jugador-tarjeta'));
    expect((card.decoration! as BoxDecoration).color, AppColors.dark.surface);
    final recent =
        JugadorPage.recentAttendance(data.playerStats(subscriber.playerId!));
    final (round, attended) = recent.firstWhere((r) => r.$2);
    expect(attended, isTrue);
    final box = tester.widget<Container>(
      inZone('jugador-fecha-$round', find.byType(Container)).first,
    );
    expect((box.decoration! as BoxDecoration).color, AppColors.dark.inverse);
    expectFull(tester, subscriber.playerId!);

    // El aviso de suspensión: negro con borde en oscuro.
    await pumpProfile(tester, suspendedId, brightness: Brightness.dark);
    final notice = tester.widget<Container>(zone('jugador-suspendido'));
    final deco = notice.decoration! as BoxDecoration;
    expect(deco.color, AppColors.dark.blackCard);
    expect(deco.border, isNotNull);
    final darkBorder = deco.border! as Border;
    expect(darkBorder.top.color, AppColors.dark.blackCardBorder);
    expect(darkBorder.top.strokeAlign, BorderSide.strokeAlignOutside);
    expect(tester.takeException(), isNull);
  });

  group('tamaños', () {
    for (final size in const [Size(320, 640), Size(1280, 800)]) {
      testWidgets('sin desbordes a ${size.width.toInt()} px', (tester) async {
        phone(tester, size);
        for (final (id, account) in [
          (subscriber.playerId!, subscriber),
          (freePlayer.playerId!, freePlayer),
          (suspendedId, null),
        ]) {
          await pumpProfile(tester, id, account: account);
          expect(tester.takeException(), isNull, reason: id);
          await tester.drag(
            inPage(find.byType(Scrollable)).first,
            const Offset(0, -3000),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: id);
          if (size.width > JugadorPage.maxContentWidth) {
            expect(
              tester.getSize(zone('jugador-tarjeta')).width,
              lessThanOrEqualTo(JugadorPage.maxContentWidth),
            );
          }
        }
      });
    }

    testWidgets('a 320 px las 10 fechas caben en una fila', (tester) async {
      phone(tester, const Size(320, 1600));
      await pumpProfile(tester, subscriber.playerId!, account: subscriber);
      final recent =
          JugadorPage.recentAttendance(data.playerStats(subscriber.playerId!));
      final tops = {
        for (final (round, _) in recent)
          tester.getTopLeft(zone('jugador-fecha-$round')).dy,
      };
      expect(tops, hasLength(1));
      final card = tester.getRect(zone('jugador-asistencia'));
      for (final (round, _) in recent) {
        final r = tester.getRect(zone('jugador-fecha-$round'));
        expect(r.left, greaterThanOrEqualTo(card.left));
        expect(r.right, lessThanOrEqualTo(card.right));
      }
      // Las cuatro cifras, del mismo alto.
      final heights = {
        for (final k in ['partidos', 'goles', 'amarillas', 'rojas'])
          tester.getSize(zone('jugador-$k')).height,
      };
      expect(heights, hasLength(1));
    });

    for (final width in const [320.0, 390.0]) {
      testWidgets('con letra grande (1,5) a ${width.toInt()} px no se '
          'desborda', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        phone(tester, Size(width, 3000));
        for (final (id, account) in [
          (subscriber.playerId!, subscriber),
          (freePlayer.playerId!, freePlayer),
          (turno.playerId!, turno),
          (suspendedId, null),
        ]) {
          await pumpProfile(tester, id, account: account);
          expect(tester.takeException(), isNull, reason: id);
          expectStats(tester, id);
        }
        // Las cuatro cifras siguen del mismo alto.
        final heights = {
          for (final k in ['partidos', 'goles', 'amarillas', 'rojas'])
            tester.getSize(zone('jugador-$k')).height,
        };
        expect(heights, hasLength(1));
      });
    }

    for (final (width, scale) in const [(320.0, 1.5), (390.0, 2.0)]) {
      testWidgets('a ${width.toInt()} px con letra $scale las cuatro cifras y '
          'los cuatro rótulos se achican lo mismo', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        phone(tester, Size(width, 1600));
        // El suspendido tiene cifras de dos dígitos y de uno.
        await pumpProfile(tester, suspendedId);
        expect(tester.takeException(), isNull);

        final stats = data.playerStats(suspendedId);
        final cards = {
          'partidos': ('${stats.matches}', 'PARTIDOS'),
          'goles': ('${stats.goals}', 'GOLES'),
          'amarillas': ('${stats.yellows}', 'AMARILLAS'),
          'rojas': ('${stats.reds}', 'ROJAS'),
        };
        // Tamaño efectivo: la letra del texto por la escala con que se
        // dibuja (ancho en pantalla / ancho propio).
        double effective(Finder text) {
          final p = tester.renderObject<RenderParagraph>(text);
          expect(p.didExceedMaxLines, isFalse);
          final drawn = tester.getRect(text).width / p.size.width;
          return (p.text.style!.fontSize!) * drawn;
        }

        final values = <double>{}, labels = <double>{};
        for (final MapEntry(key: k, value: (v, l)) in cards.entries) {
          final value = inZone('jugador-$k', find.text(v));
          final label = inZone('jugador-$k', find.text(l));
          values.add(double.parse(effective(value).toStringAsFixed(2)));
          labels.add(double.parse(effective(label).toStringAsFixed(2)));
          // Cada texto entero dentro de su tarjeta.
          final card = tester.getRect(zone('jugador-$k'));
          for (final t in [value, label]) {
            final r = tester.getRect(t);
            expect(r.left, greaterThanOrEqualTo(card.left), reason: k);
            expect(r.right, lessThanOrEqualTo(card.right), reason: k);
            final p = tester.renderObject<RenderParagraph>(t);
            expect(
              p.size.width,
              greaterThanOrEqualTo(
                  p.getMaxIntrinsicWidth(double.infinity) - 0.01),
              reason: k,
            );
          }
        }
        expect(values, hasLength(1), reason: '$values');
        expect(labels, hasLength(1), reason: '$labels');
        // "AMARILLAS" no cabe a ese ancho con esa letra: se achican.
        expect(labels.single, lessThan(10));
      });
    }

    testWidgets('a 390 px con la letra normal, la cifra del mockup (24)', (
      tester,
    ) async {
      // (Los rótulos dependen de la letra: en las pruebas no se carga
      // Montserrat y "AMARILLAS" es más ancha que en el teléfono.)
      phone(tester, tall);
      await pumpProfile(tester, subscriber.playerId!, account: subscriber);
      final value = tester.renderObject<RenderParagraph>(
        inZone('jugador-goles', find.byType(Text)).first,
      );
      expect(value.text.style!.fontSize, 24);
    });
  });

  group('revisión', () {
    testWidgets('el turno-jugador desde el plantel ve su perfil bloqueado', (
      tester,
    ) async {
      prefsAccount(turno);
      phone(tester, tall);
      await pumpApp(tester);
      // Equipos → Arturo Prat → Primera → su fila.
      expect(data.player(turno.playerId!)!.clubId, 'ap');
      expect(data.player(turno.playerId!)!.serieId, 'primera');
      await openFromRoster(tester, turno.playerId!);
      expect(selectedTab(tester), 'Equipos');
      expectLocked(tester, turno.playerId!);
    });

    testWidgets('el atrás del teléfono cierra el perfil abierto desde Más', (
      tester,
    ) async {
      prefsAccount(subscriber);
      phone(tester);
      await pumpApp(tester);
      await openMyProfile(tester);
      expect(page, findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      expect(find.text('Mi perfil de jugador'), findsOneWidget);
      expect(selectedTab(tester), 'Más');
    });

    testWidgets('"Elige tu club" se abre sobre la barra (navegador raíz)', (
      tester,
    ) async {
      prefsVisitor('bo');
      phone(tester);
      await pumpApp(tester);
      await openTab(tester, 'Más');
      await tester.tap(find.textContaining('Cambiar'));
      await tester.pumpAndSettle();

      final title = find.text('Elige tu club');
      expect(title, findsOneWidget);
      final element = tester.element(title);
      expect(
        Navigator.of(element),
        same(Navigator.of(element, rootNavigator: true)),
      );
      // La hoja llega al borde inferior y tapa la barra.
      final sheet = tester.getRect(find.byType(BottomSheet));
      expect(sheet.bottom, tester.view.physicalSize.height);
      expect(sheet.top, lessThan(tester.getRect(nav).top));
    });

    testWidgets('iniciales del escudo junto al club en 7/800', (tester) async {
      phone(tester, tall);
      await pumpProfile(tester, subscriber.playerId!, account: subscriber);
      final club = data.club(data.player(subscriber.playerId!)!.clubId)!;
      final style = tester
          .widget<Text>(inZone('jugador-club', find.text(club.initials)))
          .style!;
      expect(style.fontSize, AppText.profileClubInitialsSize);
      expect(style.fontWeight, FontWeight.w800);
    });

    testWidgets('aviso de suspensión: relleno 12/14 en claro, sin sumar el '
        'borde', (tester) async {
      phone(tester, tall);
      await pumpProfile(tester, suspendedId);
      final notice = zone('jugador-suspendido');
      final box = tester.getRect(notice);
      final icon = tester.getRect(
        find.descendant(of: notice, matching: find.byIcon(Icons.block_rounded)),
      );
      final container = tester.widget<Container>(notice);
      expect(
        container.padding,
        const EdgeInsets.symmetric(
          horizontal: AppSpacing.card,
          vertical: AppSpacing.md,
        ),
      );
      // El borde no se suma: el ícono queda a 14 del borde exterior.
      expect(icon.left - box.left, AppSpacing.card);
      final text = tester.getRect(
        find.descendant(
          of: notice,
          matching: find.text(JugadorPage.suspendedNotice),
        ),
      );
      expect(text.top - box.top, greaterThanOrEqualTo(AppSpacing.md));
      expect(box.bottom - text.bottom, greaterThanOrEqualTo(AppSpacing.md));
      // En claro no lleva borde (mide lo del mockup); en oscuro va por fuera.
      final border = (container.decoration! as BoxDecoration).border!
          as Border;
      expect(border, const Border());
    });

    testWidgets('tarjeta del jugador: borde solo en oscuro, mismas medidas',
        (tester) async {
      phone(tester, tall);
      final rects = <Brightness, Rect>{};
      for (final b in Brightness.values) {
        await pumpProfile(
          tester,
          subscriber.playerId!,
          account: subscriber,
          brightness: b,
        );
        final card = zone('jugador-tarjeta');
        final border =
            (tester.widget<Container>(card).decoration! as BoxDecoration)
                .border! as Border;
        expect(
          border.top.color,
          b == Brightness.dark
              ? AppColors.dark.raisedBorder
              : AppColors.light.raisedBorder,
        );
        expect(border.top.strokeAlign, BorderSide.strokeAlignOutside);
        rects[b] = tester.getRect(card);
        // El nombre sigue donde lo pone el mockup (relleno 16 + avatar 84
        // + separación 16).
        expect(
          tester.getRect(zone('jugador-nombre')).left - rects[b]!.left,
          AppSpacing.lg + AppSizes.avatar + AppSpacing.lg,
        );
      }
      expect(rects[Brightness.dark], rects[Brightness.light]);
    });

    testWidgets('asistencia bloqueada: cuadros con el gris del tema', (
      tester,
    ) async {
      for (final b in Brightness.values) {
        phone(tester, tall);
        await pumpProfile(
          tester,
          freePlayer.playerId!,
          account: freePlayer,
          brightness: b,
        );
        final colors = b == Brightness.dark ? AppColors.dark : AppColors.light;
        final boxes = inZone(
          'jugador-asistencia-bloqueada',
          find.byWidgetPredicate(
            (w) =>
                w is Container &&
                (w.decoration as BoxDecoration?)?.color == colors.lockedBox,
          ),
        );
        expect(boxes, findsNWidgets(JugadorPage.attendanceRounds));
      }
    });

    testWidgets('"Hazte suscriptor por \$1.000" mide 56 de alto', (
      tester,
    ) async {
      phone(tester, tall);
      await pumpProfile(tester, freePlayer.playerId!, account: freePlayer);
      expect(
        tester.getSize(zone('jugador-suscribirse')).height,
        AppSizes.filledButton,
      );
    });
  });
}

/// Repositorio de prueba: todo desde la memoria.
class _TestRepository implements LeagueRepository {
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
