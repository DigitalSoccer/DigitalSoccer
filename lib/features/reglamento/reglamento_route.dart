import 'package:flutter/material.dart';

import '../shell/shell_actions.dart';
import 'reglamento_page.dart';

/// Abre "Reglamento" (mockup "Reglamento"). Es el ÚNICO punto de
/// navegación a la pantalla: hoy, Más → "Reglamento" (para todos los
/// perfiles). El panel de administración del mockup también enlaza aquí
/// ("Subir y actualizar documentos"); se conectará en su etapa.
///
/// Se abre siempre dentro de la pestaña Más: el mockup "Reglamento" tiene
/// Más activa en la barra y su "Volver" lleva a Más. La barra inferior
/// sigue a la vista (como Noticias).
void openRules(BuildContext context) {
  final route = MaterialPageRoute<void>(builder: (_) => const ReglamentoPage());
  final shell = ShellActions.maybeOf(context);
  if (shell != null) {
    shell.openInMore(route);
  } else {
    Navigator.of(context).push(route);
  }
}
