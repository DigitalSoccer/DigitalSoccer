import 'package:flutter/material.dart';

import '../../data/league_data.dart';
import '../../shared/coming_soon.dart';

/// Abre el perfil de un jugador (mockup "Jugador"). Es el ÚNICO punto de
/// navegación al perfil (hoy, desde el plantel del detalle del equipo).
///
/// Se abre sobre la pantalla actual, dentro de la misma pestaña: la barra
/// inferior sigue a la vista.
///
/// TEMPORAL: el perfil de jugador se construye más adelante; mientras tanto
/// abre el marcador. Al construirlo se reemplaza solo la ruta.
void openPlayerProfile(BuildContext context, Player player) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          const ComingSoon(title: 'Perfil de jugador', stage: 3, pushed: true),
    ),
  );
}
