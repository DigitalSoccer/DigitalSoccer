import 'package:anfa_chiguayante/core/business_rules.dart';
import 'package:anfa_chiguayante/core/theme.dart';
import 'package:anfa_chiguayante/shared/striped_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('los colores de marca del mockup', () {
    expect(AppColors.light.brand, const Color(0xFFFFC700));
    expect(AppColors.light.inverse, const Color(0xFF111111));
    expect(AppColors.light.background, const Color(0xFFF5F4F0));
  });

  test('los pares de texto cumplen contraste WCAG AA en claro y oscuro', () {
    for (final (name, c) in [('claro', AppColors.light), ('oscuro', AppColors.dark)]) {
      final pairs = {
        'texto / fondo': (c.text, c.background),
        'texto / tarjeta': (c.text, c.surface),
        'secundario / fondo': (c.textMuted, c.background),
        'secundario / tarjeta': (c.textMuted, c.surface),
        'sobre amarillo': (c.onBrand, c.brand),
        'invertido': (c.onInverse, c.inverse),
        'texto / fila de mi equipo': (c.text, c.ownTeam),
        'cabecera': (c.onHeader, c.header),
        'cabecera secundario': (c.onHeaderMuted, c.header),
        'amarillo sobre cabecera': (c.brand, c.header),
        'texto / amarillo suave': (c.text, c.brandSoft),
        'cifras / tarjeta': (c.textSoft, c.surface),
        'cifras / fila de mi equipo': (c.textSoft, c.ownTeam),
        'encabezado de la tabla': (c.onHeader, c.header),
      };
      pairs.forEach((label, p) {
        expect(contrast(p.$1, p.$2), greaterThanOrEqualTo(4.5),
            reason: '$name: $label');
      });
    }
  });

  test('el botón amarillo deshabilitado se lee (4,5:1) en claro y oscuro', () {
    // P. ej. "Procesando pago…" de Suscripción.
    const disabled = {WidgetState.disabled};
    for (final brightness in Brightness.values) {
      final style = buildAppTheme(brightness).filledButtonTheme.style!;
      final text = style.foregroundColor!.resolve(disabled)!;
      final fill = style.backgroundColor!.resolve(disabled)!;
      expect(contrast(text, fill), greaterThanOrEqualTo(4.5),
          reason: brightness.name);
      // El habilitado sigue siendo negro sobre amarillo.
      final c = brightness == Brightness.dark ? AppColors.dark : AppColors.light;
      expect(style.backgroundColor!.resolve({}), c.brand);
      expect(style.foregroundColor!.resolve({}), c.onBrand);
    }
  });

  test('la tarjeta negra se distingue y su texto se lee en claro y oscuro', () {
    for (final (name, c) in [('claro', AppColors.light), ('oscuro', AppColors.dark)]) {
      for (final (label, text) in [
        ('blanco', c.onHeader),
        ('secundario', c.onHeaderMuted),
        ('amarillo', c.brand),
      ]) {
        expect(contrast(text, c.blackCard), greaterThanOrEqualTo(4.5),
            reason: '$name: $label sobre tarjeta negra');
      }
      // Forma visible (3:1, componente de interfaz) sobre el fondo y sobre
      // las tarjetas (píldora "Suspendido"): por el relleno o por el borde.
      for (final (label, under) in [
        ('fondo', c.background),
        ('tarjeta', c.surface),
      ]) {
        final best = [contrast(c.blackCard, under), contrast(c.blackCardBorder, under)]
            .reduce((a, b) => a > b ? a : b);
        expect(best, greaterThanOrEqualTo(3), reason: '$name: sobre $label');
      }
    }
  });

  test('la tarjeta montada se distingue del fondo en oscuro por su borde', () {
    // En claro el borde es transparente (el mockup no lo tiene).
    expect(AppColors.light.raisedBorder.a, 0);
    final c = AppColors.dark;
    // Sin borde, la tarjeta casi no se distingue del fondo...
    expect(contrast(c.surface, c.background), lessThan(1.5));
    // ...con el borde, sí (3:1, componente de interfaz), también sobre la
    // cabecera, donde empieza la tarjeta.
    expect(c.raisedBorder.a, 1);
    expect(contrast(c.raisedBorder, c.background), greaterThanOrEqualTo(3));
    expect(contrast(c.raisedBorder, c.header), greaterThanOrEqualTo(3));
  });

  test('la tarjeta de noticia se distingue del fondo en oscuro', () {
    // En claro, el borde de las tarjetas del mockup.
    expect(AppColors.light.newsCardBorder, AppColors.light.border);
    final c = AppColors.dark;
    // El afiche de tono oscuro empieza casi del color del fondo, y el borde
    // de las tarjetas no basta para separarlo...
    final (darkStart, _, _) = AppNewsTones.of('oscuro');
    expect(contrast(darkStart, c.background), lessThan(1.5));
    expect(contrast(c.border, c.background), lessThan(3));
    // ...el de la tarjeta de noticia, sí (3:1, componente de interfaz),
    // también contra el afiche oscuro que rodea.
    expect(c.newsCardBorder.a, 1);
    expect(contrast(c.newsCardBorder, c.background), greaterThanOrEqualTo(3));
    expect(contrast(c.newsCardBorder, darkStart), greaterThanOrEqualTo(3));
  });

  testWidgets('la etiqueta de noticia usa los colores de la marca del tema',
      (tester) async {
    for (final (brightness, c) in [
      (Brightness.light, AppColors.light),
      (Brightness.dark, AppColors.dark),
    ]) {
      late BuildContext context;
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(brightness),
        home: Builder(builder: (ctx) {
          context = ctx;
          return const SizedBox();
        }),
      ));
      expect(AppNewsTones.tag(context, 'azul'), (c.brand, c.onBrand));
      expect(AppNewsTones.tag(context, 'amarillo'), (c.onBrand, c.brand));
      // Se lee sobre la etiqueta.
      expect(contrast(c.onBrand, c.brand), greaterThanOrEqualTo(4.5));
    }
  });

  test('el cuadro bloqueado de la asistencia se ve tras la atenuación', () {
    for (final (name, c) in [('claro', AppColors.light), ('oscuro', AppColors.dark)]) {
      final seen = Color.alphaBlend(
        c.lockedBox.withValues(alpha: AppOpacity.locked),
        c.surface,
      );
      expect(contrast(seen, c.surface), greaterThanOrEqualTo(2),
          reason: name);
    }
  });

  testWidgets('botón relleno de 56 (mockup) y de contorno de 52',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(onPressed: () {}, child: const Text('Relleno')),
            OutlinedButton(onPressed: () {}, child: const Text('Contorno')),
          ],
        ),
      ),
    ));
    expect(tester.getSize(find.byType(FilledButton)).height,
        AppSizes.filledButton);
    expect(AppSizes.filledButton, 56);
    expect(tester.getSize(find.byType(OutlinedButton)).height,
        AppSizes.outlinedButton);
    expect(AppSizes.outlinedButton, 52);
    final style = Theme.of(tester.element(find.byType(FilledButton)))
        .filledButtonTheme
        .style!;
    final text = style.textStyle!.resolve({})!;
    expect(text.fontSize, 16);
    expect(text.fontWeight, FontWeight.w800);
    final shape =
        style.shape!.resolve({})! as RoundedRectangleBorder;
    expect(shape.borderRadius, BorderRadius.circular(16));
  });

  test('el brillo del esqueleto se nota en claro y oscuro', () {
    for (final (name, c) in [('claro', AppColors.light), ('oscuro', AppColors.dark)]) {
      expect(contrast(c.skeleton, c.skeletonHighlight), greaterThan(1.1),
          reason: name);
      expect(c.skeletonHighlight.computeLuminance(),
          greaterThan(c.skeleton.computeLuminance()),
          reason: name);
    }
  });

  test('iniciales del escudo con los tamaños del mockup', () {
    expect(AppText.shieldInitialsSize(26), 9);
    expect(AppText.shieldInitialsSize(28), 10);
    expect(AppText.shieldInitialsSize(32), 10);
    expect(AppText.shieldInitialsSize(44), 15);
    expect(AppText.shieldInitialsSize(52), 16);
    expect(AppText.shieldInitialsSize(60), 18);
  });

  test('montos en pesos chilenos', () {
    expect(formatClp(BusinessRules.clubInscription), r'$50.000');
    expect(formatClp(BusinessRules.playerSubscription), r'$1.000');
  });

  _headerEdge();
}

/// Modo oscuro: la cabecera negra se distingue del fondo (decisión de Diego,
/// etapa 4).
///
/// Umbral: 3:1, el de WCAG 1.4.11 para el borde de un componente de
/// interfaz, el mismo que ya cumplen la tarjeta negra, la tarjeta montada y
/// la de noticia en oscuro. Cuenta el relleno de la cabecera o su línea
/// inferior ([AppColors.headerEdge]), lo que contraste más. Antes del cambio
/// la cabecera (`#050505`, sin línea) daba 1,06:1 sobre el fondo `#0F0F0E`.
void _headerEdge() {
  group('cabecera negra en oscuro', () {
    test('se distingue del fondo (3:1) por su relleno o su línea inferior',
        () {
      final c = AppColors.dark;
      // El relleno sigue negro y casi no se distingue del fondo...
      expect(contrast(c.header, c.background), lessThan(1.5));
      // ...la línea inferior, sí.
      expect(c.headerEdge.a, 1);
      final best = [
        contrast(c.header, c.background),
        contrast(c.headerEdge, c.background),
      ].reduce((a, b) => a > b ? a : b);
      expect(best, greaterThanOrEqualTo(3));
      // La línea también se ve sobre la propia cabecera.
      expect(contrast(c.headerEdge, c.header), greaterThanOrEqualTo(3));
    });

    test('el texto sobre la cabecera se lee (4,5:1) en claro y oscuro', () {
      for (final (name, c) in [
        ('claro', AppColors.light),
        ('oscuro', AppColors.dark),
      ]) {
        for (final (label, text) in [
          ('blanco', c.onHeader),
          ('secundario', c.onHeaderMuted),
          ('amarillo', c.brand),
        ]) {
          expect(contrast(text, c.header), greaterThanOrEqualTo(4.5),
              reason: '$name: $label');
        }
      }
    });

    test('lo que usa el negro de la cabecera se sigue distinguiendo', () {
      final c = AppColors.dark;
      // Encabezado de la tabla (sobre la tarjeta): se separa de la tarjeta
      // al menos tanto como el fondo de la pantalla.
      expect(contrast(c.header, c.surface),
          greaterThanOrEqualTo(contrast(c.background, c.surface)));
      // Tarjeta negra: con su borde, sobre el fondo y sobre la cabecera.
      expect(contrast(c.blackCardBorder, c.background), greaterThanOrEqualTo(3));
      expect(contrast(c.blackCardBorder, c.header), greaterThanOrEqualTo(3));
      // Tarjeta montada sobre la cabecera: su borde sobre la cabecera.
      expect(contrast(c.raisedBorder, c.header), greaterThanOrEqualTo(3));
    });

    test('el modo claro no cambia', () {
      final c = AppColors.light;
      expect(c.header, const Color(0xFF111111));
      expect(c.headerEdge.a, 0);
    });

    Future<RenderObject> pumpHeader(
        WidgetTester tester, Brightness brightness,
        {bool bottomEdge = true}) async {
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(brightness),
        home: Align(
          alignment: Alignment.topCenter,
          child: StripedHeader(
            bottomEdge: bottomEdge,
            child: const SizedBox(width: 300, height: 80),
          ),
        ),
      ));
      // Sin la transición de tema entre un caso y otro.
      await tester.pumpAndSettle();
      return tester.renderObject(find.descendant(
          of: find.byType(StripedHeader), matching: find.byType(CustomPaint)));
    }

    testWidgets('la cabecera dibuja la línea inferior solo en oscuro',
        (tester) async {
      final dark = await pumpHeader(tester, Brightness.dark);
      final size = tester.getSize(find.byType(StripedHeader));
      expect(
        dark,
        paints
          ..rect(color: AppColors.dark.header)
          ..rect(
            rect: Rect.fromLTWH(0, size.height - AppSizes.cardBorder,
                size.width, AppSizes.cardBorder),
            color: AppColors.dark.headerEdge,
          ),
      );

      // En claro (como el mockup) y sin la línea pedida: solo el relleno.
      final light = await pumpHeader(tester, Brightness.light);
      expect(light, paintsExactlyCountTimes(#drawRect, 1));
      final noEdge =
          await pumpHeader(tester, Brightness.dark, bottomEdge: false);
      expect(noEdge, paintsExactlyCountTimes(#drawRect, 1));
    });
  });
}
