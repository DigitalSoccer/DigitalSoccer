import 'package:flutter/material.dart';

import '../shell/shell_actions.dart';
import 'suscripcion_page.dart';

/// Abre la pantalla Suscripción (mockup "Suscripción"). Es el ÚNICO punto
/// de navegación a ella: "Hazte suscriptor" de Inicio, "Suscripción" de Más
/// y, en el perfil de jugador, la invitación sin suscripción y los
/// beneficios.
///
/// Se abre siempre dentro de la pestaña Más: el mockup "Suscripción" tiene
/// Más activa en la barra y su "Volver" lleva a Más (como Noticias y
/// Reglamento). La barra inferior sigue a la vista; abrirla cierra lo que
/// hubiera abierto antes en Más (p. ej., el perfil de jugador).
void openSubscription(BuildContext context) {
  final route =
      MaterialPageRoute<void>(builder: (_) => const SuscripcionPage());
  final shell = ShellActions.maybeOf(context);
  if (shell != null) {
    shell.openInMore(route);
  } else {
    Navigator.of(context).push(route);
  }
}
