import 'package:flutter/widgets.dart';

/// Acciones de la navegación principal (`MainShell`) que se piden desde
/// cualquier pestaña: abrir algo dentro de la pestaña Equipos o Más, o ir al
/// buscador de Equipos.
///
/// Fuera de la app (una pantalla sola en las pruebas) no hay
/// [ShellActions]: quien la pide usa su propio navegador.
class ShellActions extends InheritedWidget {
  /// Muestra la pestaña Equipos y abre [route] sobre la grilla de clubes
  /// (cierra lo que hubiera abierto antes en la pestaña).
  final void Function(Route<void> route) openInTeams;

  /// Muestra la pestaña Más y abre [route] sobre su menú (cierra lo que
  /// hubiera abierto antes en la pestaña).
  final void Function(Route<void> route) openInMore;

  /// Muestra la pestaña Equipos en la grilla, con el buscador enfocado.
  final VoidCallback searchTeams;

  const ShellActions({
    super.key,
    required this.openInTeams,
    required this.openInMore,
    required this.searchTeams,
    required super.child,
  });

  static ShellActions? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ShellActions>();

  @override
  bool updateShouldNotify(ShellActions oldWidget) => false;
}
