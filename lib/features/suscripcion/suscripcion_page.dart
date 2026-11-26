import 'package:flutter/material.dart';

import '../../core/business_rules.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../data/league_data.dart';
import '../../data/league_scope.dart';
import '../../shared/check_mark.dart';
import '../../shared/dashed_box.dart';
import '../../shared/external_link.dart' show showNotice;
import '../../shared/header_back_button.dart';
import '../../shared/striped_header.dart';
import '../inicio/inicio_page.dart';
import '../inicio/overlap_layout.dart';
import '../jugador/jugador_route.dart';
import 'simulated_payment.dart';

/// Lo que muestra Suscripción según la sesión.
enum SubscriptionView {
  /// Sin cuenta: el plan, y el botón pide iniciar sesión.
  visitor,

  /// Cuenta sin jugador (administrador): el plan, sin botón.
  noPlayer,

  /// Jugador sin suscripción (también el turno que es jugador): el mockup,
  /// con "Suscribirme por $1.000".
  available,

  /// Suscripción activa (de los datos, pagada en esta sesión o "Ver la app
  /// como" Suscriptor): el estado final del mockup, "Suscripción activa".
  active,
}

/// Suscripción (mockup "Suscripción"; observación de Diego: "Visualmente me
/// gusta, debemos ver bien cómo gestionar el pago"): cabecera negra con
/// franjas y "Volver"; tarjeta del plan montada sobre ella con el nombre, el
/// precio y los beneficios; "Medio de pago"; el botón "Suscribirme por
/// $1.000" con su nota y, tras pagar, "Suscripción activa" y "Ver mi
/// perfil".
///
/// **Cambio pedido: pago SIMULADO**, sin proveedor real
/// ([SubscriptionPayments]): no se piden ni se guardan datos de tarjeta, la
/// caja del medio de pago es solo visual y se avisa que no se cobra nada.
/// El éxito deja la suscripción activa solo en la sesión del teléfono
/// ([SessionController.subscribe]), nunca en los datos.
///
/// Se abre con `openSubscription` (dentro de la pestaña Más). Los
/// beneficios salen de los datos ya cargados (`LeagueData.benefits`) y el
/// precio, de las reglas de negocio: no hay esqueleto ni error de carga.
class SuscripcionPage extends StatefulWidget {
  const SuscripcionPage({super.key});

  /// Textos del mockup.
  static const String eyebrow = 'SUSCRIPCIÓN';
  static const String title = 'Juega con tu perfil completo';
  static const String planName = 'Suscripción de jugador';
  static const String planDetail = 'Un pago por jugador';
  static const String paymentLabel = 'MEDIO DE PAGO';
  static const String note = 'Tu aporte financia la plataforma de la liga.';
  static const String activeTitle = 'Suscripción activa';
  static const String activeBody = 'Ya puedes ver tu perfil de jugador.';
  static const String viewProfile = 'Ver mi perfil';

  /// Caja del medio de pago, como el mockup: solo visual, no se toca ni
  /// captura nada.
  /// TODO(asociación): medio de pago real (pregunta abierta).
  static const String paymentPlaceholder = '[Medio de pago por definir]';

  /// Precio desde las reglas de negocio ($1.000 por jugador).
  static String get price => formatClp(BusinessRules.playerSubscription);
  static String get subscribeLabel => 'Suscribirme por $price';

  /// Aviso de que el pago es una simulación (no está en el mockup; hace
  /// falta para no engañar mientras no haya un medio de pago real).
  /// TODO(decisión): texto y lugar del aviso.
  static const String simulationNotice = 'Pago simulado: no se cobra nada.';

  /// Mientras se "procesa" el pago simulado, en el botón.
  /// TODO(decisión): el mockup no dibuja el estado intermedio.
  static const String processing = 'Procesando pago…';

  /// Si el pago simulado no se completa (con el simulado no pasa; queda
  /// para cuando haya un medio real).
  /// TODO(decisión): el mockup no dibuja el error; texto mínimo.
  static const String paymentError =
      'No pudimos completar el pago. Intenta de nuevo.';

  /// Visitante: el botón lleva al ingreso (como "Iniciar sesión" de Más).
  /// TODO(decisión): el mockup no dibuja la pantalla sin cuenta.
  static const String loginLabel = 'Inicia sesión para suscribirte';

  /// Cuenta sin jugador (administrador): no hay a quién suscribir.
  /// TODO(decisión): el mockup no dibuja este caso; texto mínimo.
  static const String noPlayerText =
      'La suscripción es para cuentas de jugador.';

  /// Ancho máximo del contenido en pantallas anchas (igual que Inicio).
  static const double maxContentWidth = InicioPage.maxContentWidth;

  /// Qué ve cada sesión. La suscripción es de la cuenta
  /// ([Session.hasSubscription]), no del perfil.
  /// TODO(decisión): cuenta ya suscrita, visitante y cuenta sin jugador
  /// (el mockup solo dibuja al jugador antes y después de pagar).
  static SubscriptionView viewFor(Session? session) {
    final account = session?.account;
    if (session == null || account == null) return SubscriptionView.visitor;
    if (session.hasSubscription) return SubscriptionView.active;
    if (account.playerId == null) return SubscriptionView.noPlayer;
    return SubscriptionView.available;
  }

  @override
  State<SuscripcionPage> createState() => _SuscripcionPageState();
}

class _SuscripcionPageState extends State<SuscripcionPage> {
  /// Sin confirmación previa: el pago es simulado y no es irreversible
  /// (vive en la sesión del teléfono), y el mockup no la dibuja.
  ///
  /// El "pago en curso" vive en la sesión ([SessionController.subscribing]),
  /// no en la pantalla: si se sale mientras se procesa y se vuelve a abrir
  /// Suscripción (o "Hazte suscriptor" de Inicio la reemplaza), la nueva
  /// muestra "Procesando pago…" y no cobra otra vez. El pago termina igual
  /// (como uno real ya enviado) y la sesión queda suscrita; la pantalla
  /// cerrada no se toca ni avisa.
  /// TODO(decisión): qué pasa al salir durante el "procesando".
  Future<void> _subscribe() async {
    final controller = SessionScope.of(context);
    if (controller.subscribing) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final paid = await controller.subscribe(
      () => SubscriptionPayments.pay(BusinessRules.playerSubscription),
    );
    if (!mounted) return;
    if (paid == false) showNotice(messenger, SuscripcionPage.paymentError);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final data = LeagueScope.of(context);
    final controller = SessionScope.of(context);
    final session = controller.session;
    final view = SuscripcionPage.viewFor(session);
    final playerId = session?.account?.playerId;

    Widget section(Widget child, EdgeInsets padding) => _Constrained(
      child: Padding(padding: padding, child: child),
    );

    final Widget action = switch (view) {
      SubscriptionView.available => _Subscribe(
        processing: controller.subscribing,
        onPressed: _subscribe,
      ),
      SubscriptionView.visitor => _Subscribe(
        key: const ValueKey('suscripcion-ingresar'),
        label: SuscripcionPage.loginLabel,
        onPressed: controller.logout,
      ),
      SubscriptionView.noPlayer => Text(
        SuscripcionPage.noPlayerText,
        key: const ValueKey('suscripcion-sin-jugador'),
        textAlign: TextAlign.center,
        style: AppText.subscriptionNote(context),
      ),
      SubscriptionView.active => _Active(
        onViewProfile: playerId == null
            ? null
            : () => openPlayerProfile(context, playerId),
      ),
    };

    return Scaffold(
      backgroundColor: c.background,
      body: ListView(
        key: const PageStorageKey('suscripcion'),
        padding: EdgeInsets.zero,
        children: [
          OverlapLayout(
            overlap: AppSpacing.subscriptionOverlap,
            header: _Header(onBack: () => Navigator.of(context).maybePop()),
            card: _Constrained(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screen,
                ),
                child: _PlanCard(benefits: data.benefits),
              ),
            ),
          ),
          // Sin jugador no hay nada que pagar: sin medio de pago ni aviso.
          if (view != SubscriptionView.noPlayer)
            section(
              _PaymentMethod(
                // El aviso de la simulación solo mientras se puede pagar.
                showSimulationNotice: view != SubscriptionView.active,
              ),
              const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.lg,
                AppSpacing.screen,
                0,
              ),
            ),
          section(
            KeyedSubtree(
              key: const ValueKey('suscripcion-accion'),
              child: action,
            ),
            const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.lg,
              AppSpacing.screen,
              AppSpacing.subscriptionBottom,
            ),
          ),
        ],
      ),
    );
  }
}

/// Centra el contenido con un ancho máximo (pantallas anchas).
class _Constrained extends StatelessWidget {
  final Widget child;

  const _Constrained({required this.child});

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(
        maxWidth: SuscripcionPage.maxContentWidth,
      ),
      child: child,
    ),
  );
}

// ---------------------------------------------------------------------------
// Cabecera negra (`padding: 12px 20px 90px 12px`): "Volver", "SUSCRIPCIÓN"
// y el título.

class _Header extends StatelessWidget {
  final VoidCallback onBack;

  const _Header({required this.onBack});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    return StripedHeader(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md + top,
        AppSpacing.xl,
        AppSpacing.subscriptionHeaderBottom,
      ),
      child: _Constrained(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HeaderBackButton(label: 'Volver', onTap: onBack),
            Padding(
              padding: const EdgeInsetsDirectional.only(start: AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    SuscripcionPage.eyebrow,
                    style: AppText.eyebrow(context, color: c.brand),
                  ),
                  const SizedBox(height: AppSpacing.tight),
                  Semantics(
                    container: true,
                    header: true,
                    child: Text(
                      SuscripcionPage.title,
                      style: AppText.heroTitle(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tarjeta del plan: nombre, precio y beneficios.

class _PlanCard extends StatelessWidget {
  final List<Benefit> benefits;

  const _PlanCard({required this.benefits});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      key: const ValueKey('suscripcion-plan'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.planCardX,
        AppSpacing.planCardTop,
        AppSpacing.planCardX,
        AppSpacing.planCardX,
      ),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppRadius.planCard),
        // Solo se ve en oscuro, para separar la tarjeta del fondo.
        border: AppBorders.raised(context),
        boxShadow: AppShadows.raised(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _PlanHeading(),
          if (benefits.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            for (var i = 0; i < benefits.length; i++) ...[
              if (i > 0) const SizedBox(height: AppSpacing.md),
              _Perk(
                key: ValueKey('suscripcion-beneficio-${benefits[i].id}'),
                text: benefits[i].summary,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Nombre del plan a la izquierda y precio a la derecha, alineados abajo
/// (el `flex` con `space-between` y `align-items: flex-end` del mockup):
/// si falta ancho, el nombre se parte en líneas y el precio sigue a la
/// derecha. Solo si ni así cabe (una palabra del nombre no entraría junto
/// al precio, p. ej. a 320 px con letra 1,5), el precio baja.
class _PlanHeading extends StatelessWidget {
  const _PlanHeading();

  /// Ancho del precio y de la palabra más larga del nombre, con la letra
  /// del usuario.
  static ({double price, double word}) measure(BuildContext context) {
    final base = DefaultTextStyle.of(context).style;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    double width(String text, TextStyle style, {bool word = false}) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: base.merge(style)),
        textDirection: direction,
        textScaler: scaler,
      )..layout();
      final w = word ? painter.minIntrinsicWidth : painter.width;
      painter.dispose();
      return w;
    }

    final title = width(
      SuscripcionPage.planName,
      AppText.planTitle(context),
      word: true,
    );
    final detail = width(
      SuscripcionPage.planDetail,
      AppText.planSubtitle(context),
      word: true,
    );
    return (
      price: width(SuscripcionPage.price, AppText.planPrice(context)),
      word: title > detail ? title : detail,
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = Column(
      key: const ValueKey('suscripcion-plan-nombre'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(SuscripcionPage.planName, style: AppText.planTitle(context)),
        const SizedBox(height: AppSpacing.hairline),
        Text(SuscripcionPage.planDetail, style: AppText.planSubtitle(context)),
      ],
    );
    final price = Text(
      SuscripcionPage.price,
      key: const ValueKey('suscripcion-precio'),
      style: AppText.planPrice(context),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final m = measure(context);
        final fits = constraints.maxWidth - m.price - AppSpacing.md >= m.word;
        if (!fits) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              name,
              const SizedBox(height: AppSpacing.sm),
              price,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: name),
            const SizedBox(width: AppSpacing.md),
            price,
          ],
        );
      },
    );
  }
}

/// Círculo amarillo con el tick del mockup.
class _CheckCircle extends StatelessWidget {
  final double size;
  final double checkSize;
  final double stroke;

  const _CheckCircle({
    required this.size,
    required this.checkSize,
    required this.stroke,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: c.brand, shape: BoxShape.circle),
        child: CheckMark(
          size: checkSize,
          strokeWidth: stroke,
          color: c.onBrand,
        ),
      ),
    );
  }
}

class _Perk extends StatelessWidget {
  final String text;

  const _Perk({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const _CheckCircle(
          size: AppSizes.perkCheck,
          checkSize: AppSizes.perkCheckIcon,
          stroke: AppSizes.perkCheckStroke,
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(child: Text(text, style: AppText.perk(context))),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// "MEDIO DE PAGO": caja punteada solo visual y el aviso de la simulación.

class _PaymentMethod extends StatelessWidget {
  /// El aviso "Pago simulado" va solo mientras se puede pagar (no con la
  /// suscripción ya activa).
  final bool showSimulationNotice;

  const _PaymentMethod({required this.showSimulationNotice});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(SuscripcionPage.paymentLabel, style: AppText.eyebrow(context)),
        const SizedBox(height: AppSpacing.sm),
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSizes.paymentMethodBox,
          ),
          child: DashedBox(
            key: const ValueKey('suscripcion-medio-pago'),
            color: c.surface,
            borderColor: c.borderStrong,
            radius: AppRadius.lg,
            strokeWidth: AppSizes.paymentMethodBorder,
            // Arriba y abajo, solo para la letra grande: con la normal la
            // caja mide los 60 del mockup.
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.sm,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSizes.paymentMethodBox - 2 * AppSpacing.sm,
              ),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      Icons.credit_card_outlined,
                      size: AppSizes.paymentMethodIcon,
                      color: c.textMuted,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      SuscripcionPage.paymentPlaceholder,
                      style: AppText.paymentMethod(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (showSimulationNotice) ...[
          const SizedBox(height: AppSpacing.sm),
          Row(
            key: const ValueKey('suscripcion-simulado'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Icon(
                  Icons.info_outline_rounded,
                  size: AppSizes.simulationIcon,
                  color: c.text,
                ),
              ),
              const SizedBox(width: AppSpacing.tight),
              Expanded(
                child: Text(
                  SuscripcionPage.simulationNotice,
                  style: AppText.simulationNotice(context),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Botón amarillo con su nota; mientras se procesa, deshabilitado con el
// indicador.

class _Subscribe extends StatelessWidget {
  final String? label;
  final bool processing;
  final VoidCallback onPressed;

  const _Subscribe({
    super.key,
    this.label,
    this.processing = false,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: processing,
          child: FilledButton(
            key: const ValueKey('suscripcion-boton'),
            onPressed: processing ? null : onPressed,
            child: processing
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: AppSizes.buttonProgress,
                        height: AppSizes.buttonProgress,
                        child: CircularProgressIndicator(
                          strokeWidth: AppSizes.buttonProgressStroke,
                          // El color del texto del botón deshabilitado.
                          color: c.textMuted,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      const Flexible(
                        child: Text(
                          SuscripcionPage.processing,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  )
                : Text(
                    label ?? SuscripcionPage.subscribeLabel,
                    textAlign: TextAlign.center,
                  ),
          ),
        ),
        const SizedBox(height: AppSpacing.gap),
        Text(
          SuscripcionPage.note,
          textAlign: TextAlign.center,
          style: AppText.subscriptionNote(context),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// "Suscripción activa" (tarjeta negra) y "Ver mi perfil".

class _Active extends StatelessWidget {
  /// `null` si la cuenta no tiene jugador (no hay perfil que ver).
  final VoidCallback? onViewProfile;

  const _Active({required this.onViewProfile});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          liveRegion: true,
          child: Container(
            key: const ValueKey('suscripcion-activa'),
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: c.blackCard,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              // Solo en oscuro, por fuera.
              border: AppBorders.blackCard(context),
            ),
            child: Row(
              children: [
                const _CheckCircle(
                  size: AppSizes.activeCheck,
                  checkSize: AppSizes.activeCheckIcon,
                  stroke: AppSizes.activeCheckStroke,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        SuscripcionPage.activeTitle,
                        style: AppText.activeTitle(context),
                      ),
                      if (onViewProfile != null) ...[
                        const SizedBox(height: AppSpacing.hairline),
                        Text(
                          SuscripcionPage.activeBody,
                          style: AppText.activeBody(context),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (onViewProfile case final onTap?) ...[
          const SizedBox(height: AppSpacing.gap),
          OutlinedButton(
            key: const ValueKey('suscripcion-ver-perfil'),
            style: OutlinedButton.styleFrom(
              textStyle: AppText.secondaryButton(context),
            ),
            onPressed: onTap,
            child: const Text(
              SuscripcionPage.viewProfile,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ],
    );
  }
}
