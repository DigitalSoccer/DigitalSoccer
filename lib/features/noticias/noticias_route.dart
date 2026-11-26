import 'package:flutter/material.dart';

import '../shell/shell_actions.dart';
import 'noticias_page.dart';

/// Abre "Noticias y anuncios" (mockup "Noticias"). Es el ÚNICO punto de
/// navegación a la pantalla: "Noticias y anuncios" de Más y, en Inicio, la
/// campana, "Ver todas" y las tarjetas de noticias (en el mockup las tres
/// enlazan a "Noticias").
///
/// Se abre siempre dentro de la pestaña Más, aunque se toque desde Inicio:
/// el mockup "Noticias" tiene Más activa en la barra y su "Volver" lleva a
/// Más (igual que el detalle del club, que siempre se abre en Equipos). La
/// barra inferior sigue a la vista.
/// TODO(decisión): desde Inicio se abre en Más (como el mockup) y "Volver"
/// lleva al menú de Más, no a Inicio.
void openNews(BuildContext context) {
  final route = MaterialPageRoute<void>(builder: (_) => const NoticiasPage());
  final shell = ShellActions.maybeOf(context);
  if (shell != null) {
    shell.openInMore(route);
  } else {
    Navigator.of(context).push(route);
  }
}
