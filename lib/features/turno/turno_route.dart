import 'package:flutter/material.dart';

import '../../shared/coming_soon.dart';
import '../shell/shell_actions.dart';
import 'turno_page.dart';

/// Abre "Papeletas de la fecha" (mockup "Turno"). Es el ÚNICO punto de
/// navegación a la pantalla: Más → "Panel del turno" (perfil Turno y
/// administrador).
///
/// Se abre siempre dentro de la pestaña Más: el mockup "Turno" tiene Más
/// activa en la barra y su "Volver" lleva a Más (como Noticias y
/// Reglamento). La barra inferior sigue a la vista.
void openTurno(BuildContext context) {
  final route = MaterialPageRoute<void>(builder: (_) => const TurnoPage());
  final shell = ShellActions.maybeOf(context);
  if (shell != null) {
    shell.openInMore(route);
  } else {
    Navigator.of(context).push(route);
  }
}

/// Abre la papeleta digital de un partido (mockup "Papeleta"). Es el ÚNICO
/// punto de navegación a ella, desde las tarjetas de "Papeletas de la
/// fecha". Se abre sobre la lista, dentro de la misma pestaña, así "Volver"
/// regresa a la lista (que ya muestra el estado nuevo tras enviar).
///
/// TEMPORAL: la papeleta digital es la pantalla 2 de la etapa 4; mientras
/// tanto se abre un marcador.
void openScoresheet(BuildContext context, String matchId) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ComingSoon(
        key: ValueKey('papeleta-digital-$matchId'),
        title: 'Papeleta digital',
        stage: 4,
        pushed: true,
      ),
    ),
  );
}
