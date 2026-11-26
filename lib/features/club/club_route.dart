import 'package:flutter/material.dart';

import '../../data/league_data.dart';
import '../../shared/coming_soon.dart';
import '../shell/shell_actions.dart';

/// Abre el detalle de un club. Es el ÚNICO punto de navegación al detalle
/// (desde Equipos y Clasificación).
///
/// Se abre siempre dentro de la pestaña Equipos, aunque se toque desde otra
/// pestaña: el mockup "Club" tiene Equipos activa en la barra y su botón
/// "Volver a equipos" lleva a la grilla de clubes. La barra inferior sigue
/// a la vista.
///
/// TEMPORAL: el detalle del club se construye más adelante; mientras tanto
/// abre el marcador. Al construirlo se reemplaza solo la ruta.
void openClubDetail(BuildContext context, Club club) {
  final route = MaterialPageRoute<void>(
    builder: (_) => const ComingSoon(title: 'Club', stage: 3, pushed: true),
  );
  final shell = ShellActions.maybeOf(context);
  if (shell != null) {
    shell.openInTeams(route);
  } else {
    Navigator.of(context).push(route);
  }
}
