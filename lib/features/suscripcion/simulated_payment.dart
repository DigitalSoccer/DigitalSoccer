import 'package:flutter/foundation.dart';

/// Cobra [amount] pesos y devuelve si el pago se completó.
typedef SubscriptionPayment = Future<bool> Function(int amount);

/// Pago de la suscripción de jugador. **SIMULADO**: no hay proveedor de
/// pago, SDK, pasarela ni enlace; no se piden ni se guardan datos de
/// tarjeta y no se cobra nada. Solo espera [processingTime] (el estado
/// "procesando" de la pantalla) y responde que se completó.
///
/// Es el ÚNICO punto que "cobra". El código de la app solo lo lee ([pay]);
/// las pruebas lo reemplazan con [overrideForTesting] y lo restauran al
/// terminar.
/// TODO(asociación): medio de pago real (pregunta abierta en
/// docs/LIGASUR.md). Integrar un proveedor no se hace sin autorización.
abstract final class SubscriptionPayments {
  /// Cuánto dura el "procesando" simulado.
  /// TODO(decisión): el mockup no dibuja el estado intermedio.
  static const Duration processingTime = Duration(milliseconds: 1200);

  static SubscriptionPayment _pay = simulate;

  /// El pago que usa la app.
  static SubscriptionPayment get pay => _pay;

  /// Reemplaza el pago en las pruebas; `null` vuelve al simulado.
  @visibleForTesting
  static void overrideForTesting(SubscriptionPayment? payment) =>
      _pay = payment ?? simulate;

  /// El pago simulado: no sale de la app.
  static Future<bool> simulate(int amount) async {
    await Future<void>.delayed(processingTime);
    return true;
  }
}
