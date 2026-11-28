import 'package:flutter/material.dart';

import '../shell/shell_actions.dart';
import 'admin_page.dart';

/// Abre el "Panel de la liga" (mockup "Admin"). Es el ÚNICO punto de
/// navegación a la pantalla: Más → "Panel de administración" (perfil
/// Administrador: la cuenta admin o "Ver la app como → Administrador").
///
/// Se abre siempre dentro de la pestaña Más, como "Papeletas de la fecha":
/// el mockup "Admin" tiene Más activa en la barra y su "Volver" lleva a Más.
/// La barra inferior sigue a la vista.
void openAdmin(BuildContext context) {
  final route = MaterialPageRoute<void>(builder: (_) => const AdminPage());
  final shell = ShellActions.maybeOf(context);
  if (shell != null) {
    shell.openInMore(route);
  } else {
    Navigator.of(context).push(route);
  }
}
