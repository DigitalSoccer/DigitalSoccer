import 'package:flutter/material.dart';

import 'jugador_page.dart';

/// Abre el perfil de un jugador (mockup "Jugador"). Es el ÚNICO punto de
/// navegación al perfil: desde el plantel del detalle del equipo y desde
/// "Mi perfil de jugador" de Más.
///
/// Se abre sobre la pantalla actual, dentro de la misma pestaña: la barra
/// inferior sigue a la vista (Equipos desde el plantel, Más desde "Mi
/// perfil", como el mockup).
void openPlayerProfile(BuildContext context, String playerId) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => JugadorPage(playerId: playerId),
    ),
  );
}
