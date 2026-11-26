import 'package:flutter/material.dart';

import '../../shared/coming_soon.dart';

/// Abre la pantalla Suscripción (mockup "Suscripción"). Es el ÚNICO punto
/// de navegación a ella: "Hazte suscriptor" de Inicio, "Suscripción" de Más
/// y la invitación del perfil de jugador sin suscripción.
///
/// TEMPORAL: la pantalla se construye más adelante (pago simulado, sin
/// proveedor real); mientras tanto abre el marcador. Al construirla se
/// reemplaza solo la ruta.
void openSubscription(BuildContext context) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          const ComingSoon(title: 'Suscripción', stage: 3, pushed: true),
    ),
  );
}
