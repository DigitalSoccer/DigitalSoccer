import 'package:flutter/material.dart';

import '../../shared/app_bottom_nav.dart';
import '../../shared/coming_soon.dart';
import '../inicio/inicio_page.dart';
import '../mas/mas_page.dart';
import '../partidos/partidos_page.dart';
import '../tabla/tabla_page.dart';

/// Navegación principal: Inicio · Partidos · Tabla · Equipos · Más.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  static const items = [
    AppNavItem(Icons.home_outlined, Icons.home_rounded, 'Inicio'),
    AppNavItem(Icons.calendar_month_outlined, Icons.calendar_month_rounded,
        'Partidos'),
    AppNavItem(Icons.bar_chart_rounded, Icons.bar_chart_rounded, 'Tabla'),
    AppNavItem(Icons.shield_outlined, Icons.shield_rounded, 'Equipos'),
    AppNavItem(Icons.grid_view_outlined, Icons.grid_view_rounded, 'Más'),
  ];

  static const int partidosTab = 1;
  static const int tablaTab = 2;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  /// Navegador propio de Partidos: el detalle del partido se abre dentro de
  /// la pestaña y la barra inferior sigue a la vista (mockup "Partido").
  final _partidosNavigator = GlobalKey<NavigatorState>();

  void _select(int index) {
    // Tocar Partidos estando en Partidos vuelve al fixture (el enlace de la
    // barra del mockup lleva a "Partidos").
    if (index == _index && index == MainShell.partidosTab) {
      _partidosNavigator.currentState?.popUntil((r) => r.isFirst);
      return;
    }
    setState(() => _index = index);
  }

  /// "Ver fixture →" de Inicio: muestra el fixture aunque haya un detalle
  /// abierto en Partidos. (Cambiar de pestaña con la barra lo conserva.)
  void _openFixture() {
    _partidosNavigator.currentState?.popUntil((r) => r.isFirst);
    _select(MainShell.partidosTab);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Cada pestaña conserva su estado al cambiar de una a otra.
      body: IndexedStack(
        index: _index,
        children: [
          InicioPage(
            onOpenMatches: _openFixture,
            onOpenTable: () => _select(MainShell.tablaTab),
          ),
          _TabNavigator(
            navigatorKey: _partidosNavigator,
            active: _index == MainShell.partidosTab,
            child: const PartidosPage(),
          ),
          const TablaPage(),
          const ComingSoon(title: 'Equipos', stage: 3),
          const MasPage(),
        ],
      ),
      bottomNavigationBar: AppBottomNav(
        items: MainShell.items,
        selectedIndex: _index,
        onSelected: _select,
      ),
    );
  }
}

/// Navegador de una pestaña. El botón "atrás" del teléfono cierra primero lo
/// abierto dentro de la pestaña visible.
class _TabNavigator extends StatelessWidget {
  final GlobalKey<NavigatorState> navigatorKey;
  final bool active;
  final Widget child;

  const _TabNavigator({
    required this.navigatorKey,
    required this.active,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return NavigatorPopHandler<Object?>(
      enabled: active,
      onPopWithResult: (_) => navigatorKey.currentState?.maybePop(),
      child: Navigator(
        key: navigatorKey,
        onGenerateRoute: (settings) => MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => child,
        ),
      ),
    );
  }
}
