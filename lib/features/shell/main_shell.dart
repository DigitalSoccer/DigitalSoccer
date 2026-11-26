import 'package:flutter/material.dart';

import '../../shared/app_bottom_nav.dart';
import '../equipos/equipos_page.dart';
import '../inicio/inicio_page.dart';
import '../mas/mas_page.dart';
import '../partidos/partidos_page.dart';
import '../tabla/tabla_page.dart';
import 'shell_actions.dart';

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
  static const int equiposTab = 3;
  static const int masTab = 4;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  /// Navegadores propios de Partidos y Equipos: el detalle del partido y el
  /// del club se abren dentro de su pestaña y la barra inferior sigue a la
  /// vista (mockups "Partido" y "Club").
  final _partidosNavigator = GlobalKey<NavigatorState>();
  final _equiposNavigator = GlobalKey<NavigatorState>();

  /// Navegador de Más: "Mi perfil de jugador" y "Noticias y anuncios" se
  /// abren dentro de la pestaña con la barra a la vista y Más activa
  /// (mockups "Jugador" y "Noticias").
  final _masNavigator = GlobalKey<NavigatorState>();

  /// Buscador de Equipos, que "Buscar equipo" enfoca.
  final _teamSearch = FocusNode(debugLabel: 'Buscar club');

  @override
  void dispose() {
    _teamSearch.dispose();
    super.dispose();
  }

  GlobalKey<NavigatorState>? _navigatorOf(int index) => switch (index) {
        MainShell.partidosTab => _partidosNavigator,
        MainShell.equiposTab => _equiposNavigator,
        MainShell.masTab => _masNavigator,
        _ => null,
      };

  /// Cierra lo abierto dentro de la pestaña (vuelve a su primera pantalla).
  void _popToRoot(int index) =>
      _navigatorOf(index)?.currentState?.popUntil((r) => r.isFirst);

  void _select(int index) {
    // Tocar Partidos, Equipos o Más estando en ella vuelve a su primera
    // pantalla (fixture, grilla o menú): el enlace de la barra del mockup
    // lleva a esa pantalla.
    if (index == _index) {
      _popToRoot(index);
      return;
    }
    setState(() => _index = index);
  }

  /// Muestra la pestaña [index] sin cerrar lo abierto en ella.
  void _show(int index) {
    if (index != _index) setState(() => _index = index);
  }

  /// "Ver fixture →" de Inicio: muestra el fixture aunque haya un detalle
  /// abierto en Partidos. (Cambiar de pestaña con la barra lo conserva.)
  void _openFixture() {
    _popToRoot(MainShell.partidosTab);
    _show(MainShell.partidosTab);
  }

  /// Abre [route] dentro de Equipos, sobre la grilla (así "atrás" vuelve a
  /// los clubes, como "Volver a equipos" del mockup "Club").
  void _openInTeams(Route<void> route) {
    _popToRoot(MainShell.equiposTab);
    _equiposNavigator.currentState?.push(route);
    _show(MainShell.equiposTab);
  }

  /// Abre [route] dentro de Más, sobre el menú (así "atrás" vuelve a Más,
  /// como "Volver" del mockup "Noticias", que tiene Más activa).
  void _openInMore(Route<void> route) {
    _popToRoot(MainShell.masTab);
    _masNavigator.currentState?.push(route);
    _show(MainShell.masTab);
  }

  /// "Buscar equipo" de Partidos y Clasificación: la grilla de Equipos con
  /// el buscador enfocado. Se enfoca después de mostrar la pestaña (las
  /// pestañas ocultas no reciben el foco).
  void _searchTeams() {
    _popToRoot(MainShell.equiposTab);
    _show(MainShell.equiposTab);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _teamSearch.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ShellActions(
      openInTeams: _openInTeams,
      openInMore: _openInMore,
      searchTeams: _searchTeams,
      child: Scaffold(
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
            _TabNavigator(
              navigatorKey: _equiposNavigator,
              active: _index == MainShell.equiposTab,
              child: EquiposPage(searchFocus: _teamSearch),
            ),
            _TabNavigator(
              navigatorKey: _masNavigator,
              active: _index == MainShell.masTab,
              child: const MasPage(),
            ),
          ],
        ),
        bottomNavigationBar: AppBottomNav(
          items: MainShell.items,
          selectedIndex: _index,
          onSelected: _select,
        ),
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
