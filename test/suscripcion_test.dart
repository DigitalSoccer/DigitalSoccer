import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/core/business_rules.dart';
import 'package:anfa_chiguayante/core/session.dart';
import 'package:anfa_chiguayante/core/theme.dart';
import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/data/league_repository.dart';
import 'package:anfa_chiguayante/data/league_scope.dart';
import 'package:anfa_chiguayante/features/ingreso/ingreso_page.dart';
import 'package:anfa_chiguayante/features/inicio/inicio_page.dart';
import 'package:anfa_chiguayante/features/jugador/jugador_page.dart';
import 'package:anfa_chiguayante/features/mas/mas_page.dart';
import 'package:anfa_chiguayante/features/suscripcion/simulated_payment.dart';
import 'package:anfa_chiguayante/features/suscripcion/suscripcion_page.dart';
import 'package:anfa_chiguayante/features/suscripcion/suscripcion_route.dart';
import 'package:anfa_chiguayante/shared/app_bottom_nav.dart';
import 'package:anfa_chiguayante/shared/check_mark.dart';
import 'package:anfa_chiguayante/shared/dashed_box.dart';
import 'package:anfa_chiguayante/shared/external_link.dart';
import 'package:anfa_chiguayante/shared/striped_header.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Etapa 3: Suscripción (mockup "Suscripción") con pago SIMULADO.
void main() {
  const dataPath = 'assets/data/sample_data.json';
  final data = LeagueData.fromJson(
    jsonDecode(File(dataPath).readAsStringSync()) as Map<String, dynamic>,
  );

  UserAccount accountOf(Profile p) =>
      data.users.firstWhere((u) => u.profile == p);
  final subscriber = accountOf(Profile.subscriber);
  final freePlayer = accountOf(Profile.player);
  final turno = accountOf(Profile.turno);
  final admin = accountOf(Profile.admin);

  final page = find.byType(SuscripcionPage);
  Finder inPage(Finder f) => find.descendant(of: page, matching: f);
  Finder zone(String key) => inPage(find.byKey(ValueKey(key)));
  Finder inZone(String key, Finder f) =>
      find.descendant(of: zone(key), matching: f);

  final button = zone('suscripcion-boton');
  final nav = find.byType(AppBottomNav);
  String selectedTab(WidgetTester tester) {
    final bar = tester.widget<AppBottomNav>(nav);
    return bar.items[bar.selectedIndex].label;
  }

  const tall = Size(390, 1400);

  // Montserrat de verdad (la que trae la app): el ancho del precio y del
  // nombre del plan decide si van en la misma línea, y la letra de prueba
  // por omisión es mucho más ancha.
  setUpAll(() async {
    final loader = FontLoader(AppFonts.family);
    for (final w in ['Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
      loader.addFont(Future.value(ByteData.sublistView(
          File('assets/fonts/montserrat/Montserrat-$w.ttf').readAsBytesSync())));
    }
    await loader.load();
  });

  // Ningún enlace externo durante las pruebas: se registran.
  final launched = <Uri>[];
  setUp(() {
    launched.clear();
    ExternalLinks.launcher = (url) async {
      launched.add(url);
      return true;
    };
  });
  tearDown(() {
    ExternalLinks.launcher = ExternalLinks.defaultLauncher;
    SubscriptionPayments.overrideForTesting(null);
  });

  // -------------------------------------------------------------------------
  // La pantalla sola (abierta con `openSubscription` sobre una de inicio,
  // así "Volver" funciona), con la sesión que pide la prueba.

  late SessionController controller;

  Future<void> pumpPage(
    WidgetTester tester, {
    UserAccount? account,
    Profile? viewAs,
    Brightness brightness = Brightness.light,
    SessionController? session,
  }) async {
    SharedPreferences.setMockInitialValues({});
    controller = session ?? SessionController();
    if (account == null) {
      unawaited(controller.enterAsVisitor('bo'));
    } else {
      unawaited(controller.login(data, account.rut, account.password));
      if (viewAs != null) unawaited(controller.viewAs(viewAs));
    }
    // Los datos y la sesión envuelven la app, así las pantallas abiertas
    // encima (Suscripción, el perfil) también los ven.
    // Clave nueva en cada montaje: una prueba que monta varias veces no
    // hereda la pantalla abierta en la vuelta anterior.
    await tester.pumpWidget(
      SessionScope(
        key: UniqueKey(),
        controller: controller,
        child: LeagueScope(
          data: data,
          repository: _TestRepository(data),
          child: MaterialApp(
            theme: buildAppTheme(brightness),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => openSubscription(context),
                    child: const Text('Abrir'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    expect(page, findsOneWidget);
  }

  // -------------------------------------------------------------------------
  // La app completa.

  void prefsAccount(UserAccount a, {Profile? viewAs}) =>
      SharedPreferences.setMockInitialValues({
        'session_kind': 'account',
        'session_rut': a.rut,
        'session_view': ?viewAs?.name,
      });

  void prefsVisitor(String clubId) => SharedPreferences.setMockInitialValues({
        'session_kind': 'visitor',
        'session_club': clubId,
      });

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(find.descendant(of: nav, matching: find.text(label)));
    await tester.pumpAndSettle();
  }

  Future<void> tapVisible(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  /// Toca "Suscribirme" y termina el pago simulado.
  Future<void> pay(WidgetTester tester) async {
    // En pantallas bajas el botón aún no está construido: se baja hasta él.
    await tester.scrollUntilVisible(button, 200,
        scrollable: inPage(find.byType(Scrollable)).first);
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pump();
    expect(inZone('suscripcion-boton', find.text(SuscripcionPage.processing)),
        findsOneWidget);
    await tester.pump(SubscriptionPayments.processingTime);
    await tester.pumpAndSettle();
  }

  // -------------------------------------------------------------------------
  // Lo que se ve.

  /// Cabecera, tarjeta del plan y medio de pago, como el mockup. Sin
  /// [payment] (cuenta sin jugador) no hay medio de pago ni aviso; sin
  /// [notice] (ya suscrita), la caja queda y el aviso no.
  void expectPlan(
    WidgetTester tester, {
    bool payment = true,
    bool notice = true,
  }) {
    final header = inPage(find.byType(StripedHeader));
    expect(find.descendant(of: header, matching: find.text('SUSCRIPCIÓN')),
        findsOneWidget);
    expect(
      find.descendant(
          of: header, matching: find.text('Juega con tu perfil completo')),
      findsOneWidget,
    );
    expect(inZone('suscripcion-plan', find.text('Suscripción de jugador')),
        findsOneWidget);
    expect(inZone('suscripcion-plan', find.text('Un pago por jugador')),
        findsOneWidget);
    expect(
      tester.widget<Text>(zone('suscripcion-precio')).data,
      r'$1.000',
    );
    // Los cuatro beneficios del mockup, en orden, dentro de la tarjeta.
    expect(data.benefits.map((b) => b.summary), [
      'Perfil personalizado con foto y estadísticas',
      'Historial de asistencia y tarjetas',
      'Terapia y tratamiento de lesiones',
      'Acceso a premios e incentivos',
    ]);
    double? last;
    for (final b in data.benefits) {
      final perk = inZone('suscripcion-plan',
          find.byKey(ValueKey('suscripcion-beneficio-${b.id}')));
      expect(find.descendant(of: perk, matching: find.text(b.summary)),
          findsOneWidget);
      final top = tester.getTopLeft(perk).dy;
      if (last != null) expect(top, greaterThan(last));
      last = top;
    }
    // Medio de pago: solo visual, con el aviso de la simulación.
    expect(inPage(find.text('MEDIO DE PAGO')),
        payment ? findsOneWidget : findsNothing);
    expect(
      inZone('suscripcion-medio-pago',
          find.text('[Medio de pago por definir]')),
      payment ? findsOneWidget : findsNothing,
    );
    expect(
      inZone('suscripcion-simulado',
          find.text('Pago simulado: no se cobra nada.')),
      payment && notice ? findsOneWidget : findsNothing,
    );
    expect(inPage(find.text(SuscripcionPage.simulationNotice)),
        payment && notice ? findsOneWidget : findsNothing);
    // Nunca se piden datos de tarjeta.
    expect(inPage(find.byType(EditableText)), findsNothing);
  }

  void expectAvailable() {
    expect(inZone('suscripcion-boton', find.text(r'Suscribirme por $1.000')),
        findsOneWidget);
    expect(
      inZone('suscripcion-accion',
          find.text('Tu aporte financia la plataforma de la liga.')),
      findsOneWidget,
    );
    expect(zone('suscripcion-activa'), findsNothing);
    expect(zone('suscripcion-ver-perfil'), findsNothing);
  }

  void expectActive({bool withProfile = true}) {
    expect(inZone('suscripcion-activa', find.text('Suscripción activa')),
        findsOneWidget);
    expect(
      inZone('suscripcion-activa',
          find.text('Ya puedes ver tu perfil de jugador.')),
      withProfile ? findsOneWidget : findsNothing,
    );
    expect(inZone('suscripcion-ver-perfil', find.text('Ver mi perfil')),
        withProfile ? findsOneWidget : findsNothing);
    expect(button, findsNothing);
    expect(inPage(find.text(SuscripcionPage.note)), findsNothing);
    // Ya no hay nada que pagar: la caja del mockup queda, el aviso no.
    expect(zone('suscripcion-medio-pago'), findsOneWidget);
    expect(zone('suscripcion-simulado'), findsNothing);
  }

  // -------------------------------------------------------------------------

  test('el precio sale de las reglas de negocio', () {
    expect(BusinessRules.playerSubscription, 1000);
    expect(SuscripcionPage.price, formatClp(BusinessRules.playerSubscription));
    expect(SuscripcionPage.subscribeLabel, r'Suscribirme por $1.000');
  });

  test('qué ve cada sesión', () {
    SubscriptionView of(UserAccount? a, [Profile? viewAs]) =>
        SuscripcionPage.viewFor(Session(account: a, viewAs: viewAs));
    expect(SuscripcionPage.viewFor(null), SubscriptionView.visitor);
    expect(of(null), SubscriptionView.visitor);
    expect(of(freePlayer), SubscriptionView.available);
    expect(of(turno), SubscriptionView.available);
    expect(of(subscriber), SubscriptionView.active);
    expect(of(admin), SubscriptionView.noPlayer);
    // "Ver la app como" Suscriptor se ve suscrito (demostración).
    expect(of(freePlayer, Profile.subscriber), SubscriptionView.active);
    expect(of(admin, Profile.subscriber), SubscriptionView.active);
    expect(of(freePlayer, Profile.turno), SubscriptionView.available);
    // Pagada en la sesión.
    expect(
      SuscripcionPage.viewFor(
          Session(account: freePlayer, paidSubscription: true)),
      SubscriptionView.active,
    );
  });

  group('como el mockup', () {
    testWidgets('jugador sin suscripción: plan, medio de pago y botón', (
      tester,
    ) async {
      phone(tester, tall);
      await pumpPage(tester, account: freePlayer);
      expectPlan(tester);
      expectAvailable();
      expect(tester.takeException(), isNull);
    });

    testWidgets('medidas a 390 px', (tester) async {
      phone(tester);
      await pumpPage(tester, account: freePlayer);
      final header = tester.getRect(inPage(find.byType(StripedHeader)));
      final card = tester.getRect(zone('suscripcion-plan'));
      // La tarjeta sube 64 sobre la cabecera, a 16 de los bordes.
      expect(card.top, header.bottom - AppSpacing.subscriptionOverlap);
      expect(card.left, 16);
      expect(card.right, 390 - 16);
      expect(tester.getSize(zone('suscripcion-medio-pago')).height, 60);
      expect(tester.getSize(button).height, AppSizes.filledButton);
      final payment = tester.getRect(zone('suscripcion-medio-pago'));
      expect(payment.left, 16);
      expect(payment.right, 390 - 16);
      // El botón va 16 bajo la sección del medio de pago.
      final notice = tester.getRect(zone('suscripcion-simulado'));
      expect(tester.getRect(button).top, notice.bottom + AppSpacing.lg);
    });

    /// El precio a la derecha del nombre del plan y alineado abajo con él.
    void expectPriceBeside(WidgetTester tester, String reason) {
      final card = tester.getRect(zone('suscripcion-plan'));
      final price = tester.getRect(zone('suscripcion-precio'));
      final name = tester.getRect(zone('suscripcion-plan-nombre'));
      final detail = tester.getRect(
          inZone('suscripcion-plan', find.text('Un pago por jugador')));
      expect(price.right, closeTo(card.right - AppSpacing.planCardX, 0.01),
          reason: reason);
      expect(price.left, greaterThan(name.right), reason: reason);
      expect(price.bottom, closeTo(detail.bottom, 0.01), reason: reason);
      expect(price.top, lessThan(detail.bottom), reason: reason);
    }

    for (final width in const [320.0, 360.0, 375.0, 384.0, 390.0, 1280.0]) {
      testWidgets('a ${width.toInt()} px el precio va a la derecha del '
          'nombre, alineado abajo', (tester) async {
        phone(tester, Size(width, 1000));
        await pumpPage(tester, account: freePlayer);
        expectPriceBeside(tester, '$width');
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('a 390 px el nombre del plan va en una línea, como el mockup',
        (tester) async {
      phone(tester);
      await pumpPage(tester, account: freePlayer);
      final title = tester.getSize(
          inZone('suscripcion-plan', find.text('Suscripción de jugador')));
      final detail = tester.getSize(
          inZone('suscripcion-plan', find.text('Un pago por jugador')));
      // Una línea cada uno: el alto de una línea de su letra.
      expect(title.height, lessThan(14 * 2));
      expect(detail.height, lessThan(12 * 2));
    });

    testWidgets('solo si no cabe ni partiendo el nombre, el precio baja', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      phone(tester, const Size(320, 1600));
      await pumpPage(tester, account: freePlayer);
      final price = tester.getRect(zone('suscripcion-precio'));
      final name = tester.getRect(zone('suscripcion-plan-nombre'));
      expect(price.top, greaterThan(name.bottom));
      expect(price.left, name.left);
      expect(tester.takeException(), isNull);
    });

    testWidgets('los ticks con el trazo grueso del mockup', (tester) async {
      phone(tester, tall);
      await pumpPage(tester, account: freePlayer);
      for (final b in data.benefits) {
        final tick = tester.widget<CheckMark>(inZone(
            'suscripcion-beneficio-${b.id}', find.byType(CheckMark)));
        expect(tick.size, 14);
        expect(tick.strokeWidth, 3.2);
        expect(tick.color, AppColors.light.onBrand);
        final circle = tester.getSize(find.ancestor(
            of: inZone('suscripcion-beneficio-${b.id}', find.byType(CheckMark)),
            matching: find.byType(Container)).first);
        expect(circle, const Size.square(24));
      }

      await pay(tester);
      final tick = tester.widget<CheckMark>(
          inZone('suscripcion-activa', find.byType(CheckMark)));
      expect(tick.size, 18);
      expect(tick.strokeWidth, 3);
      final circle = tester.getSize(find.ancestor(
          of: inZone('suscripcion-activa', find.byType(CheckMark)),
          matching: find.byType(Container)).first);
      expect(circle, const Size.square(36));
    });

    testWidgets('tocar la caja del medio de pago no hace nada', (
      tester,
    ) async {
      phone(tester, tall);
      await pumpPage(tester, account: freePlayer);
      await tester.tap(zone('suscripcion-medio-pago'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);
      expect(find.byType(EditableText), findsNothing);
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(BottomSheet), findsNothing);
      expect(launched, isEmpty);
    });
  });

  group('pago simulado', () {
    testWidgets('flujo completo desde Más, y el perfil pasa a completo', (
      tester,
    ) async {
      final before = File(dataPath).readAsStringSync();
      prefsAccount(freePlayer);
      phone(tester, tall);
      await pumpApp(tester);

      await openTab(tester, 'Más');
      expect(find.text(r'Hazte suscriptor por $1.000'), findsOneWidget);
      expect(find.text(MasPage.profileUnsubscribed), findsOneWidget);
      await tapVisible(tester, find.text('Suscripción'));
      expect(page, findsOneWidget);
      expect(selectedTab(tester), 'Más');
      expectPlan(tester);
      expectAvailable();

      // Sin confirmación: "procesando" y luego el éxito.
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pump();
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      expect(inZone('suscripcion-boton', find.text(SuscripcionPage.processing)),
          findsOneWidget);
      expect(inZone('suscripcion-boton',
          find.byType(CircularProgressIndicator)), findsOneWidget);
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      final session = SessionScope.of(tester.element(page));
      expect(session.session!.hasSubscription, isFalse);

      await tester.pump(SubscriptionPayments.processingTime);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expectActive();
      expect(session.session!.hasSubscription, isTrue);
      // Ya no hay nada que pagar: el aviso de la simulación se va.
      expect(zone('suscripcion-simulado'), findsNothing);

      // "Ver mi perfil" abre el perfil completo, dentro de Más.
      await tapVisible(tester, zone('suscripcion-ver-perfil'));
      expect(find.byType(JugadorPage), findsOneWidget);
      expect(selectedTab(tester), 'Más');
      final profile = find.byType(JugadorPage);
      expect(
        find.descendant(
            of: profile, matching: find.byKey(const ValueKey('jugador-asistencia'))),
        findsOneWidget,
      );
      expect(
        find.descendant(
            of: profile,
            matching: find.byKey(const ValueKey('jugador-suscribirse'))),
        findsNothing,
      );
      expect(find.text(JugadorPage.benefitsTitle), findsOneWidget);

      // Más deja de invitar a suscribirse.
      await openTab(tester, 'Más');
      expect(find.byType(MasPage), findsOneWidget);
      expect(find.text('Plan de jugador'), findsOneWidget);
      expect(find.text(r'Hazte suscriptor por $1.000'), findsNothing);
      expect(find.text(MasPage.profileSubscribed), findsOneWidget);

      // Inicio también.
      await openTab(tester, 'Inicio');
      await tester.drag(
        find.descendant(
            of: find.byType(InicioPage), matching: find.byType(Scrollable)).first,
        const Offset(0, -3000),
      );
      await tester.pumpAndSettle();
      expect(find.text('Hazte suscriptor'), findsNothing);

      // Solo en la sesión del teléfono; los datos no cambian.
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('session_paid_subscription'), isTrue);
      expect(File(dataPath).readAsStringSync(), before);
      expect(
        data.users.firstWhere((u) => u.rut == freePlayer.rut).subscribed,
        isFalse,
      );
      expect(launched, isEmpty);
    });

    testWidgets('cobra una sola vez el precio de las reglas', (tester) async {
      final amounts = <int>[];
      final pending = Completer<bool>();
      SubscriptionPayments.overrideForTesting((amount) {
        amounts.add(amount);
        return pending.future;
      });
      phone(tester, tall);
      await pumpPage(tester, account: freePlayer);
      await tester.tap(button);
      await tester.pump();
      // Mientras se procesa, el botón no responde.
      await tester.tap(button, warnIfMissed: false);
      await tester.pump();
      expect(amounts, [BusinessRules.playerSubscription]);
      expect(controller.subscribing, isTrue);

      pending.complete(true);
      await tester.pumpAndSettle();
      expectActive();
      expect(amounts, hasLength(1));
      expect(controller.subscribing, isFalse);
    });

    testWidgets('salir y volver a abrir durante el "procesando" no vuelve '
        'a cobrar', (tester) async {
      final amounts = <int>[];
      final pending = Completer<bool>();
      SubscriptionPayments.overrideForTesting((amount) {
        amounts.add(amount);
        return pending.future;
      });
      phone(tester, tall);
      await pumpPage(tester, account: freePlayer);
      await tester.tap(button);
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Volver'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(page, findsNothing);

      // La pantalla nueva sigue en "Procesando pago…" y no cobra.
      await tester.tap(find.text('Abrir'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(inZone('suscripcion-boton', find.text(SuscripcionPage.processing)),
          findsOneWidget);
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      await tester.tap(button, warnIfMissed: false);
      await tester.pump();
      expect(amounts, hasLength(1));

      // Al terminar, la pantalla nueva muestra el éxito.
      pending.complete(true);
      await tester.pumpAndSettle();
      expectActive();
      expect(amounts, hasLength(1));
    });

    testWidgets('"Hazte suscriptor" de Inicio durante el "procesando" no '
        'vuelve a cobrar', (tester) async {
      final amounts = <int>[];
      final pending = Completer<bool>();
      SubscriptionPayments.overrideForTesting((amount) {
        amounts.add(amount);
        return pending.future;
      });
      prefsAccount(freePlayer);
      phone(tester, tall);
      await pumpApp(tester);
      await openTab(tester, 'Más');
      await tapVisible(tester, find.text('Suscripción'));
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pump();
      expect(amounts, hasLength(1));

      // Inicio sigue invitando mientras no termina; su tarjeta reemplaza la
      // pantalla de Suscripción por una nueva.
      await tester.tap(find.descendant(of: nav, matching: find.text('Inicio')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final invite = find.text('Hazte suscriptor');
      await tester.scrollUntilVisible(
        invite,
        300,
        scrollable: find
            .descendant(
                of: find.byType(InicioPage), matching: find.byType(Scrollable))
            .first,
      );
      await tester.tap(invite);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(page, findsOneWidget);
      expect(selectedTab(tester), 'Más');
      expect(inZone('suscripcion-boton', find.text(SuscripcionPage.processing)),
          findsOneWidget);
      await tester.tap(button, warnIfMissed: false);
      await tester.pump();
      expect(amounts, hasLength(1));

      pending.complete(true);
      await tester.pumpAndSettle();
      expectActive();
      expect(amounts, hasLength(1));
    });

    testWidgets('si el pago no se completa, avisa y se puede reintentar', (
      tester,
    ) async {
      SubscriptionPayments.overrideForTesting((_) async => false);
      phone(tester, tall);
      await pumpPage(tester, account: freePlayer);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text(SuscripcionPage.paymentError), findsOneWidget);
      expectAvailable();
      expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
      expect(controller.session!.hasSubscription, isFalse);

      // Un pago que falla con error, igual.
      SubscriptionPayments.overrideForTesting(
          (_) async => throw StateError('sin red'));
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expectAvailable();
      expect(controller.subscribing, isFalse);
      expect(controller.session!.hasSubscription, isFalse);
    });

    testWidgets('si no se puede guardar en el teléfono, no queda en '
        '"procesando"', (tester) async {
      final failing = _FailingSaveController();
      phone(tester, tall);
      await pumpPage(tester, account: freePlayer, session: failing);
      failing.failSaves = true;
      await pay(tester);
      expect(tester.takeException(), isNull);
      expect(failing.subscribing, isFalse);
      expect(failing.failedSaves, 1);
      // Queda activa en memoria.
      expectActive();
      expect(failing.session!.hasSubscription, isTrue);
    });

    testWidgets('si se sale durante el "procesando", no falla', (
      tester,
    ) async {
      phone(tester, tall);
      await pumpPage(tester, account: freePlayer);
      await tester.tap(button);
      await tester.pump();
      expect(find.text(SuscripcionPage.processing), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Volver'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(page, findsNothing);

      // El pago simulado termina con la pantalla ya cerrada: no toca la
      // pantalla (mounted) ni avisa, y la sesión queda suscrita.
      await tester.pump(SubscriptionPayments.processingTime);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(SnackBar), findsNothing);
      expect(controller.session!.hasSubscription, isTrue);
    });

    testWidgets('si se sale y el pago falla, no avisa ni falla', (
      tester,
    ) async {
      final pending = Completer<bool>();
      SubscriptionPayments.overrideForTesting((_) => pending.future);
      phone(tester, tall);
      await pumpPage(tester, account: freePlayer);
      await tester.tap(button);
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Volver'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      pending.complete(false);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text(SuscripcionPage.paymentError), findsNothing);
      expect(controller.session!.hasSubscription, isFalse);
    });

    testWidgets('si entra otra cuenta durante el "procesando", no la marca', (
      tester,
    ) async {
      final pending = Completer<bool>();
      SubscriptionPayments.overrideForTesting((_) => pending.future);
      phone(tester, tall);
      await pumpPage(tester, account: freePlayer);
      await tester.tap(button);
      await tester.pump();

      await controller.login(data, turno.rut, turno.password);
      // La sesión nueva no tiene un pago en curso.
      expect(controller.subscribing, isFalse);
      pending.complete(true);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(controller.session!.account!.rut, turno.rut);
      expect(controller.session!.hasSubscription, isFalse);
    });

    testWidgets('si se cierra sesión durante el "procesando", no falla ni '
        'marca nada', (tester) async {
      final pending = Completer<bool>();
      SubscriptionPayments.overrideForTesting((_) => pending.future);
      phone(tester, tall);
      await pumpPage(tester, account: freePlayer);
      await tester.tap(button);
      await tester.pump();

      await controller.logout();
      expect(controller.session, isNull);
      expect(controller.subscribing, isFalse);
      pending.complete(true);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(controller.session, isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('session_paid_subscription'), isFalse);
    });

    testWidgets('cerrar y volver a entrar con la misma cuenta durante el '
        '"procesando": la sesión nueva no queda suscrita', (tester) async {
      final pending = Completer<bool>();
      final amounts = <int>[];
      SubscriptionPayments.overrideForTesting((amount) {
        amounts.add(amount);
        return pending.future;
      });
      phone(tester, tall);
      await pumpPage(tester, account: freePlayer);
      await tester.tap(button);
      await tester.pump();

      await controller.logout();
      await controller.login(data, freePlayer.rut, freePlayer.password);
      await tester.pump();
      // La sesión nueva puede pagar: el pago viejo no es suyo.
      expect(controller.subscribing, isFalse);
      expect(
        inZone('suscripcion-boton', find.text(SuscripcionPage.subscribeLabel)),
        findsOneWidget,
      );

      pending.complete(true);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(controller.session!.account!.rut, freePlayer.rut);
      expect(controller.session!.hasSubscription, isFalse);
      expectAvailable();
      expect(amounts, hasLength(1));
    });

    test('la suscripción simulada vive en la sesión del teléfono', () async {
      SharedPreferences.setMockInitialValues({});
      final first = SessionController();
      await first.login(data, freePlayer.rut, freePlayer.password);
      expect(await first.subscribe(() async => true), isTrue);
      expect(first.session!.hasSubscription, isTrue);
      // Ya suscrita: no se vuelve a cobrar.
      var calls = 0;
      expect(await first.subscribe(() async => ++calls > 0), isNull);
      expect(calls, 0);
      // Se conserva al cambiar de club o de "ver como".
      await first.setClub('cs');
      await first.viewAs(Profile.turno);
      expect(first.session!.hasSubscription, isTrue);

      // Al volver a abrir la app sigue suscrita.
      final second = SessionController();
      await second.restore(data);
      expect(second.session!.hasSubscription, isTrue);

      // Al cerrar sesión se pierde (y otra cuenta no la hereda).
      await second.logout();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('session_paid_subscription'), isFalse);
      await second.login(data, turno.rut, turno.password);
      expect(second.session!.hasSubscription, isFalse);

      // Sin cuenta no se intenta.
      await second.enterAsVisitor('bo');
      expect(await second.subscribe(() async => ++calls > 0), isNull);
      expect(calls, 0);
    });

    test('sin proveedor de pago: el pago es el simulado y no hay '
        'dependencias de pago', () {
      expect(
        identical(SubscriptionPayments.pay, SubscriptionPayments.simulate),
        isTrue,
      );
      // Solo las claves de `dependencies` de pubspec.yaml.
      final deps = <String>{};
      var inDeps = false;
      for (final line in File('pubspec.yaml').readAsLinesSync()) {
        if (RegExp(r'^\S').hasMatch(line)) {
          inDeps = line.trim() == 'dependencies:';
          continue;
        }
        final key = RegExp(r'^  ([A-Za-z0-9_]+):').firstMatch(line);
        if (inDeps && key != null) deps.add(key.group(1)!);
      }
      expect(deps, containsAll(['flutter', 'shared_preferences']));
      const payments = {
        'pay',
        'flutter_stripe',
        'stripe_sdk',
        'flutter_paypal',
        'mercado_pago_mobile_checkout',
        'mercadopago_sdk',
        'transbank_sdk',
        'in_app_purchase',
        'purchases_flutter',
        'razorpay_flutter',
        'flutter_braintree',
        'square_in_app_payments',
      };
      expect(deps.intersection(payments), isEmpty);
    });

    testWidgets('el pago simulado tarda lo indicado y no abre enlaces', (
      tester,
    ) async {
      phone(tester, tall);
      await pumpPage(tester, account: freePlayer);
      await tester.tap(button);
      await tester.pump(
          SubscriptionPayments.processingTime - const Duration(milliseconds: 1));
      expect(find.text(SuscripcionPage.processing), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pumpAndSettle();
      expectActive();
      expect(launched, isEmpty);
    });
  });

  group('perfiles', () {
    testWidgets('cuenta ya suscrita: el plan activo', (tester) async {
      phone(tester, tall);
      await pumpPage(tester, account: subscriber);
      expectPlan(tester, notice: false);
      expectActive();

      await tapVisible(tester, zone('suscripcion-ver-perfil'));
      final profile = find.byType(JugadorPage);
      expect(tester.widget<JugadorPage>(profile).playerId, subscriber.playerId);
      expect(
        find.descendant(
            of: profile, matching: find.byKey(const ValueKey('jugador-asistencia'))),
        findsOneWidget,
      );
    });

    testWidgets('"Ver la app como" Suscriptor: activa (demostración)', (
      tester,
    ) async {
      phone(tester, tall);
      await pumpPage(tester, account: freePlayer, viewAs: Profile.subscriber);
      expectActive();
    });

    testWidgets('visitante: el botón pide iniciar sesión', (tester) async {
      phone(tester, tall);
      await pumpPage(tester);
      expectPlan(tester);
      expect(
        inZone('suscripcion-boton', find.text(SuscripcionPage.loginLabel)),
        findsOneWidget,
      );
      expect(inPage(find.text(SuscripcionPage.subscribeLabel)), findsNothing);
      expect(inPage(find.text(SuscripcionPage.note)), findsOneWidget);
      expect(zone('suscripcion-activa'), findsNothing);

      await tester.tap(button);
      await tester.pumpAndSettle();
      // Lleva al ingreso (como "Iniciar sesión" de Más), sin pagar.
      expect(controller.session, isNull);
    });

    testWidgets('visitante desde Inicio: va al ingreso', (tester) async {
      prefsVisitor('bo');
      phone(tester, tall);
      await pumpApp(tester);
      await tapVisible(tester, find.text('Hazte suscriptor'));
      expect(page, findsOneWidget);
      expect(selectedTab(tester), 'Más');
      await tapVisible(tester, button);
      expect(find.byType(IngresoPage), findsOneWidget);
    });

    testWidgets('turno sin suscripción: puede pagar y su perfil se completa',
        (tester) async {
      prefsAccount(turno);
      phone(tester, tall);
      await pumpApp(tester);
      await openTab(tester, 'Más');
      // El turno no tiene "Suscripción" en Más: llega desde su perfil.
      expect(find.text('Suscripción'), findsNothing);
      await tapVisible(tester, find.text('Mi perfil de jugador'));
      await tapVisible(tester, find.byKey(const ValueKey('jugador-suscribirse')));
      expect(page, findsOneWidget);
      expectPlan(tester);
      expectAvailable();

      await pay(tester);
      expectActive();
      await tapVisible(tester, zone('suscripcion-ver-perfil'));
      final profile = find.byType(JugadorPage);
      expect(tester.widget<JugadorPage>(profile).playerId, turno.playerId);
      expect(
        find.descendant(
            of: profile, matching: find.byKey(const ValueKey('jugador-asistencia'))),
        findsOneWidget,
      );
    });

    testWidgets('administrador: sin botón (no tiene jugador)', (tester) async {
      phone(tester, tall);
      await pumpPage(tester, account: admin);
      expectPlan(tester, payment: false);
      expect(button, findsNothing);
      expect(
        tester.widget<Text>(zone('suscripcion-sin-jugador')).data,
        SuscripcionPage.noPlayerText,
      );
      expect(
        inZone('suscripcion-accion', find.text(SuscripcionPage.noPlayerText)),
        findsOneWidget,
      );
      expect(zone('suscripcion-activa'), findsNothing);
    });

    testWidgets('administrador como Suscriptor: activa, sin "Ver mi perfil"', (
      tester,
    ) async {
      phone(tester, tall);
      await pumpPage(tester, account: admin, viewAs: Profile.subscriber);
      expectActive(withProfile: false);
    });
  });

  group('acceso', () {
    testWidgets('desde Más: dentro de Más, "Volver" vuelve al menú', (
      tester,
    ) async {
      prefsAccount(freePlayer);
      phone(tester, tall);
      await pumpApp(tester);
      await openTab(tester, 'Más');
      await tapVisible(tester, find.text('Suscripción'));
      expect(page, findsOneWidget);
      expect(selectedTab(tester), 'Más');
      await tester.tap(find.bySemanticsLabel('Volver'));
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      expect(find.byType(MasPage), findsOneWidget);
    });

    testWidgets('desde Inicio: se abre en Más', (tester) async {
      prefsAccount(freePlayer);
      phone(tester, tall);
      await pumpApp(tester);
      await tapVisible(tester, find.text('Hazte suscriptor'));
      expect(page, findsOneWidget);
      expect(selectedTab(tester), 'Más');
      // "Volver" lleva al menú de Más (como el mockup).
      await tester.tap(find.bySemanticsLabel('Volver'));
      await tester.pumpAndSettle();
      expect(find.byType(MasPage), findsOneWidget);
    });

    testWidgets('desde el perfil de jugador: se abre en Más', (tester) async {
      prefsAccount(freePlayer);
      phone(tester, tall);
      await pumpApp(tester);
      await openTab(tester, 'Más');
      await tapVisible(tester, find.text('Mi perfil de jugador'));
      await tapVisible(tester, find.byKey(const ValueKey('jugador-suscribirse')));
      expect(page, findsOneWidget);
      expect(selectedTab(tester), 'Más');
      // Abrirla cierra el perfil: "Volver" lleva al menú.
      expect(find.byType(JugadorPage), findsNothing);
      await tester.tap(find.bySemanticsLabel('Volver'));
      await tester.pumpAndSettle();
      expect(find.byType(MasPage), findsOneWidget);
    });

    testWidgets('desde los beneficios del perfil del suscriptor', (
      tester,
    ) async {
      prefsAccount(subscriber);
      phone(tester, tall);
      await pumpApp(tester);
      await openTab(tester, 'Más');
      await tapVisible(tester, find.text('Mi perfil de jugador'));
      await tapVisible(tester,
          find.byKey(ValueKey('beneficio-${data.profileBenefits.first.id}')));
      expect(page, findsOneWidget);
      expect(selectedTab(tester), 'Más');
      expectActive();
    });
  });

  group('diseño', () {
    testWidgets('modo oscuro', (tester) async {
      phone(tester, tall);
      await pumpPage(tester, account: freePlayer, brightness: Brightness.dark);
      expect(tester.takeException(), isNull);
      final card = tester.widget<Container>(zone('suscripcion-plan'));
      final deco = card.decoration! as BoxDecoration;
      expect(deco.color, AppColors.dark.surface);
      final border = deco.border! as Border;
      expect(border.top.color, AppColors.dark.raisedBorder);
      expect(border.top.strokeAlign, BorderSide.strokeAlignOutside);
      final box = tester.widget<DashedBox>(zone('suscripcion-medio-pago'));
      expect(box.color, AppColors.dark.surface);
      expect(box.borderColor, AppColors.dark.borderStrong);
      expect(box.strokeWidth, AppSizes.paymentMethodBorder);

      await pay(tester);
      expect(tester.takeException(), isNull);
      final active = tester.widget<Container>(zone('suscripcion-activa'));
      final activeDeco = active.decoration! as BoxDecoration;
      expect(activeDeco.color, AppColors.dark.blackCard);
      expect((activeDeco.border! as Border).top.color,
          AppColors.dark.blackCardBorder);
    });

    testWidgets('modo claro: los colores del mockup', (tester) async {
      phone(tester, tall);
      await pumpPage(tester, account: subscriber);
      final deco = tester.widget<Container>(zone('suscripcion-plan')).decoration!
          as BoxDecoration;
      expect(deco.color, const Color(0xFFFFFFFF));
      expect(deco.borderRadius, BorderRadius.circular(22));
      final active = tester.widget<Container>(zone('suscripcion-activa'));
      expect((active.decoration! as BoxDecoration).color,
          const Color(0xFF111111));
      final box = tester.widget<DashedBox>(zone('suscripcion-medio-pago'));
      expect(box.borderColor, const Color(0xFFD2CFC6));
    });

    for (final size in const [Size(320, 640), Size(1280, 800)]) {
      testWidgets('sin desbordes a ${size.width.toInt()} px', (tester) async {
        phone(tester, size);
        for (final (account, viewAs) in [
          (freePlayer, null),
          (subscriber, null),
          (null, null),
          (admin, null),
          (admin, Profile.subscriber),
        ]) {
          await pumpPage(tester, account: account, viewAs: viewAs);
          expect(tester.takeException(), isNull, reason: '${account?.name}');
          await tester.drag(inPage(find.byType(Scrollable)).first,
              const Offset(0, -2000));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '${account?.name}');
        }
        // "Procesando" y éxito.
        await pumpPage(tester, account: freePlayer);
        await pay(tester);
        expect(tester.takeException(), isNull);

        if (size.width == 1280) {
          // Contenido centrado con el ancho máximo.
          final card = tester.getRect(zone('suscripcion-plan'));
          expect(card.width,
              SuscripcionPage.maxContentWidth - 2 * AppSpacing.screen);
          expect(card.center.dx, closeTo(640, 0.01));
        } else {
          // A 320 el precio sigue a la derecha del nombre (como el mockup).
          final price = tester.getRect(zone('suscripcion-precio'));
          final name = tester.getRect(zone('suscripcion-plan-nombre'));
          expect(price.left, greaterThan(name.right));
        }
      });
    }

    for (final width in const [320.0, 390.0]) {
      testWidgets('con letra grande (1,5) a ${width.toInt()} px no se '
          'desborda', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        phone(tester, Size(width, 2400));
        for (final account in [freePlayer, subscriber, null, admin]) {
          await pumpPage(tester, account: account);
          expect(tester.takeException(), isNull, reason: '${account?.name}');
        }
        await pumpPage(tester, account: freePlayer);
        // La caja del medio de pago crece con la letra en vez de cortarse.
        expect(tester.getSize(zone('suscripcion-medio-pago')).height,
            greaterThanOrEqualTo(60));
        await tester.tap(button);
        await tester.pump();
        expect(tester.takeException(), isNull);
        await tester.pump(SubscriptionPayments.processingTime);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expectActive();
      });
    }

    testWidgets('lector de pantalla: los botones tienen su acción', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      phone(tester, tall);
      await pumpPage(tester, account: freePlayer);

      expect(
        tester.getSemantics(button),
        isSemantics(
          label: SuscripcionPage.subscribeLabel,
          isButton: true,
          hasTapAction: true,
          isEnabled: true,
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Volver')),
        isSemantics(isButton: true, hasTapAction: true),
      );
      expect(
        tester.getSemantics(inPage(find.text(SuscripcionPage.title))),
        isSemantics(label: SuscripcionPage.title, isHeader: true),
      );

      // El doble toque paga; mientras procesa, el botón queda deshabilitado.
      tester.semantics.tap(find.semantics.byLabel(SuscripcionPage.subscribeLabel));
      await tester.pump();
      expect(
        tester.getSemantics(button),
        isSemantics(isEnabled: false, hasTapAction: false),
      );
      await tester.pump(SubscriptionPayments.processingTime);
      await tester.pumpAndSettle();
      expectActive();
      expect(
        tester.getSemantics(zone('suscripcion-ver-perfil')),
        isSemantics(
          label: SuscripcionPage.viewProfile,
          isButton: true,
          hasTapAction: true,
        ),
      );
      tester.semantics.tap(find.semantics.byLabel(SuscripcionPage.viewProfile));
      await tester.pumpAndSettle();
      expect(find.byType(JugadorPage), findsOneWidget);

      // "Volver" con el lector de pantalla.
      tester.semantics.tap(find.semantics.byLabel('Volver'));
      await tester.pumpAndSettle();
      tester.semantics.tap(find.semantics.byLabel('Volver'));
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      handle.dispose();
    });

    testWidgets('lector de pantalla: el visitante va al ingreso', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      phone(tester, tall);
      await pumpPage(tester);
      expect(
        tester.getSemantics(button),
        isSemantics(
          label: SuscripcionPage.loginLabel,
          isButton: true,
          hasTapAction: true,
        ),
      );
      tester.semantics.tap(find.semantics.byLabel(SuscripcionPage.loginLabel));
      await tester.pumpAndSettle();
      expect(controller.session, isNull);
      handle.dispose();
    });
  });
}

/// Repositorio de prueba: todo desde la memoria.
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

/// Sesión cuyo guardado en el teléfono falla (desde que se pide).
class _FailingSaveController extends SessionController {
  bool failSaves = false;
  int failedSaves = 0;

  @override
  Future<void> persist() async {
    if (!failSaves) return super.persist();
    failedSaves++;
    throw StateError('sin espacio');
  }
}
